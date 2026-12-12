import uuid

from django.conf import settings
from django.db import models


class Provider(models.Model):
    class Kind(models.TextChoices):
        REST_DIAL = "rest_dial", "REST dial API"
        SIP_TRUNK = "sip_trunk", "SIP trunk"
        ACCESS_NUMBER = "access_number", "Access number + PIN"

    class HealthStatus(models.TextChoices):
        UNKNOWN = "unknown", "Unknown"
        HEALTHY = "healthy", "Healthy"
        DEGRADED = "degraded", "Degraded"
        DOWN = "down", "Down"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    name = models.CharField(max_length=120)
    kind = models.CharField(max_length=20, choices=Kind.choices)
    credentials = models.JSONField(default=dict, blank=True)
    is_active = models.BooleanField(default=True)
    health_status = models.CharField(
        max_length=10, choices=HealthStatus.choices, default=HealthStatus.UNKNOWN
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "telephony_providers"

    def __str__(self):
        return f"{self.name} ({self.get_kind_display()})"


class CallSession(models.Model):
    class Status(models.TextChoices):
        INITIATED = "initiated", "Initiated"
        ACTIVE = "active", "Active"
        ENDED = "ended", "Ended"
        FAILED = "failed", "Failed"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="call_sessions"
    )
    to_number = models.CharField(max_length=20)
    provider = models.ForeignKey(
        Provider, on_delete=models.PROTECT, related_name="call_sessions"
    )
    provider_call_id = models.CharField(max_length=120, blank=True, db_index=True)
    status = models.CharField(max_length=12, choices=Status.choices, default=Status.INITIATED)
    rate_snapshot_minor = models.PositiveIntegerField(help_text="KES minor per minute, locked at start")
    started_at = models.DateTimeField(null=True, blank=True)
    ended_at = models.DateTimeField(null=True, blank=True)
    duration_seconds = models.PositiveIntegerField(null=True, blank=True)
    billed_minor = models.BigIntegerField(null=True, blank=True)
    end_reason = models.CharField(max_length=40, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "call_sessions"
        ordering = ["-created_at"]
        indexes = [models.Index(fields=["user", "-created_at"])]

    def __str__(self):
        return f"{self.user.phone} → {self.to_number} [{self.status}]"
