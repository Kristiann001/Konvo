from celery import shared_task
from django.utils import timezone

from .models import CallSession
from .providers import get_adapter
from .services import bill_session, mark_failed

# CDRs may lag the call end by seconds–minutes depending on provider.
POLL_INTERVAL_SECONDS = 30
MAX_POLLS = 40  # ~20 minutes of polling before giving up


@shared_task(bind=True, max_retries=MAX_POLLS)
def poll_cdr(self, session_id: str):
    """Poll the provider for a call's CDR and bill when available."""
    try:
        session = CallSession.objects.get(pk=session_id)
    except CallSession.DoesNotExist:
        return

    if session.status in (CallSession.Status.ENDED, CallSession.Status.FAILED):
        return

    provider_call_id = session.provider_call_id
    if not provider_call_id:
        mark_failed(session, "no_provider_call_id")
        return

    try:
        adapter = get_adapter(session.provider)
        cdr = adapter.fetch_cdr(provider_call_id)
    except Exception as exc:
        # Transient provider error — retry with backoff.
        raise self.retry(exc=exc, countdown=POLL_INTERVAL_SECONDS)

    if cdr is None:
        # Not ready yet — reschedule.
        if self.request.retries >= MAX_POLLS:
            mark_failed(session, "cdr_timeout")
            return
        raise self.retry(countdown=POLL_INTERVAL_SECONDS)

    if not cdr.answered:
        mark_failed(session, cdr.end_reason or "not_answered")
        return

    session.status = CallSession.Status.ACTIVE
    session.started_at = session.started_at or timezone.now()
    session.save(update_fields=["status", "started_at"])
    bill_session(session, cdr.duration_seconds, cdr.end_reason or "completed")


@shared_task
def reconcile_open_calls():
    """Celery beat job: poll CDRs for calls that should have ended.

    Scheduled every 2 minutes; catches sessions whose immediate poll chain
    exhausted retries or calls longer than the per-call poll window.
    """
    from datetime import timedelta

    cutoff = timezone.now() - timedelta(minutes=2)
    stale = CallSession.objects.filter(
        status__in=[CallSession.Status.INITIATED, CallSession.Status.ACTIVE],
        created_at__lt=cutoff,
    )[:50]
    for session in stale:
        poll_cdr.delay(str(session.id))
