from celery import shared_task

from . import services


@shared_task
def expire_stale_topups() -> int:
    return services.expire_stale_topups()
