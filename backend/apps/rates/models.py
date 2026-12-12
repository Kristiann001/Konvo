import uuid

from django.db import models


class RateCard(models.Model):
    """Retail per-minute rate for a destination prefix (digits, no '+')."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    destination_prefix = models.CharField(max_length=8, db_index=True)
    retail_rate_minor = models.PositiveIntegerField(help_text="KES minor units per minute")
    label = models.CharField(max_length=120, blank=True)
    is_active = models.BooleanField(default=True)
    effective_from = models.DateTimeField(auto_now_add=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "rate_cards"
        ordering = ["-effective_from"]
        constraints = [
            models.UniqueConstraint(
                fields=["destination_prefix", "effective_from"],
                name="uniq_rate_prefix_effective",
            )
        ]

    def __str__(self):
        return f"{self.destination_prefix} → {self.retail_rate_minor} minor/min"


class ProviderCostRate(models.Model):
    """Wholesale cost per minute we pay a telephony provider."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    provider = models.ForeignKey(
        "telephony.Provider", on_delete=models.CASCADE, related_name="cost_rates"
    )
    destination_prefix = models.CharField(max_length=8, db_index=True)
    cost_rate_minor = models.PositiveIntegerField(help_text="KES minor units per minute")
    effective_from = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "provider_cost_rates"
        ordering = ["-effective_from"]
        constraints = [
            models.UniqueConstraint(
                fields=["provider", "destination_prefix", "effective_from"],
                name="uniq_costrate_provider_prefix_effective",
            )
        ]

    def __str__(self):
        return f"{self.provider.name} {self.destination_prefix} → {self.cost_rate_minor}"
