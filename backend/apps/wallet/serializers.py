from rest_framework import serializers

from .models import LedgerEntry


class LedgerEntrySerializer(serializers.ModelSerializer):
    class Meta:
        model = LedgerEntry
        fields = (
            "id",
            "entry_type",
            "amount_minor",
            "balance_after_minor",
            "reference_type",
            "memo",
            "created_at",
        )
        read_only_fields = fields
