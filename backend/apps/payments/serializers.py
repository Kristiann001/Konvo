from rest_framework import serializers

from .models import TopUp


class TopUpSerializer(serializers.ModelSerializer):
    class Meta:
        model = TopUp
        fields = (
            "id",
            "method",
            "amount_minor",
            "currency",
            "status",
            "mpesa_phone",
            "card_last4",
            "failure_reason",
            "created_at",
            "completed_at",
        )
        read_only_fields = fields


class MpesaStkSerializer(serializers.Serializer):
    amount_minor = serializers.IntegerField(min_value=1)
    phone = serializers.CharField(max_length=20)


class CardCheckoutSerializer(serializers.Serializer):
    amount_minor = serializers.IntegerField(min_value=1)
