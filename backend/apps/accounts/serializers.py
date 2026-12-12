from rest_framework import serializers

from .models import User


class UserSerializer(serializers.ModelSerializer):
    balance_minor = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ("id", "phone", "name", "email", "balance_minor", "date_joined")
        read_only_fields = ("id", "phone", "date_joined")

    def get_balance_minor(self, obj):
        wallet = getattr(obj, "wallet", None)
        return wallet.balance_minor if wallet else 0
