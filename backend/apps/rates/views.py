from django.conf import settings
from rest_framework import serializers
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.wallet import services as wallet_services

from .services import resolve_rate


class QuoteSerializer(serializers.Serializer):
    to = serializers.CharField()


class QuoteView(APIView):
    def get(self, request):
        to = request.query_params.get("to", "")
        rate = resolve_rate(to)
        if rate is None:
            return Response(
                {"error": {"code": "no_rate", "message": "No rate for this destination"}},
                status=404,
            )

        balance = wallet_services.balance_of(request.user)
        # max whole minutes the balance can cover
        max_minutes = balance // rate.retail_rate_minor if rate.retail_rate_minor else 0
        return Response(
            {
                "to": to,
                "destination": rate.label or rate.destination_prefix,
                "rate_minor_per_min": rate.retail_rate_minor,
                "currency": "KES",
                "max_duration_seconds": max_minutes * 60,
                "min_balance_minor": settings.MIN_BALANCE_TO_DIAL_MINOR,
            }
        )
