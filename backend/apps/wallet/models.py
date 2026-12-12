import uuid

from django.conf import settings
from django.db import models


class Wallet(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.OneToOneField(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="wallet"
    )
    balance_minor = models.BigIntegerField(default=0)
    currency = models.CharField(max_length=3, default="KES")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = "wallets"

    def __str__(self):
        return f"{self.user.phone} — {self.balance_minor} {self.currency}"


class LedgerEntry(models.Model):
    """Immutable append-only record of every balance change."""

    class EntryType(models.TextChoices):
        TOPUP = "topup", "Top-up"
        CALL_CHARGE = "call_charge", "Call charge"
        REFUND = "refund", "Refund"
        ADJUSTMENT = "adjustment", "Adjustment"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    wallet = models.ForeignKey(Wallet, on_delete=models.PROTECT, related_name="entries")
    entry_type = models.CharField(max_length=20, choices=EntryType.choices)
    amount_minor = models.BigIntegerField()  # + credit / - debit
    balance_after_minor = models.BigIntegerField()
    reference_type = models.CharField(max_length=30)
    reference_id = models.UUIDField()
    idempotency_key = models.CharField(max_length=120, unique=True)
    memo = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    class Meta:
        db_table = "ledger_entries"
        ordering = ["-created_at"]
        indexes = [
            models.Index(fields=["wallet", "-created_at"]),
            models.Index(fields=["reference_type", "reference_id"]),
        ]

    def __str__(self):
        return f"{self.entry_type} {self.amount_minor} → {self.balance_after_minor}"
