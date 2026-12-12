from rest_framework import serializers

from .models import CallSession


class CallSessionSerializer(serializers.ModelSerializer):
    class Meta:
        model = CallSession
        fields = (
            "id",
            "to_number",
            "status",
            "rate_snapshot_minor",
            "started_at",
            "ended_at",
            "duration_seconds",
            "billed_minor",
            "end_reason",
            "created_at",
        )
        read_only_fields = fields


class InitiateCallSerializer(serializers.Serializer):
    to = serializers.CharField(max_length=20)
