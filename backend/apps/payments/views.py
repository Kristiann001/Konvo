import logging

from django.conf import settings
from rest_framework import generics, status
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.accounts.views import normalize_phone

from . import card, mpesa, services
from .models import TopUp
from .serializers import (
    CardCheckoutSerializer,
    MpesaStkSerializer,
    TopUpSerializer,
)

logger = logging.getLogger("konvo.payments")


def _validate_amount(amount_minor: int) -> int | None:
    """Return error response data or None if valid."""
    if amount_minor < settings.MIN_TOPUP_MINOR:
        return {"error": {"code": "amount_too_small", "message": f"Minimum top-up is KES {settings.MIN_TOPUP_MINOR / 100:.2f}"}}
    if amount_minor > 1_000_000:  # KES 10,000 sanity cap
        return {"error": {"code": "amount_too_large", "message": "Maximum top-up is KES 10,000"}}
    return None


class MpesaStkView(APIView):
    def post(self, request):
        serializer = MpesaStkSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        err = _validate_amount(data["amount_minor"])
        if err:
            return Response(err, status=status.HTTP_400_BAD_REQUEST)

        try:
            phone = normalize_phone(data["phone"])
        except ValueError:
            return Response(
                {"error": {"code": "invalid_phone", "message": "Invalid M-Pesa phone number"}},
                status=status.HTTP_400_BAD_REQUEST,
            )

        amount_kes = data["amount_minor"] // 100
        topup = TopUp.objects.create(
            user=request.user,
            method=TopUp.Method.MPESA,
            amount_minor=data["amount_minor"],
            mpesa_phone=phone,
        )
        try:
            resp = mpesa.stk_push(
                phone_e164=phone,
                amount_kes=amount_kes,
                account_ref=str(topup.id)[:12],
                desc="Konvo top-up",
            )
        except mpesa.MpesaError as exc:
            services.fail_topup(topup, str(exc))
            return Response(
                {"error": {"code": "mpesa_error", "message": str(exc)}},
                status=status.HTTP_502_BAD_GATEWAY,
            )

        topup.provider_ref = resp.get("CheckoutRequestID", "")
        topup.save(update_fields=["provider_ref"])
        return Response(
            {"topup_id": str(topup.id), "status": topup.status},
            status=status.HTTP_202_ACCEPTED,
        )


class CardCheckoutView(APIView):
    def post(self, request):
        serializer = CardCheckoutSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        amount = serializer.validated_data["amount_minor"]

        err = _validate_amount(amount)
        if err:
            return Response(err, status=status.HTTP_400_BAD_REQUEST)

        topup = TopUp.objects.create(
            user=request.user,
            method=TopUp.Method.CARD,
            amount_minor=amount,
        )
        try:
            session = card.create_checkout(
                topup_id=str(topup.id),
                amount_minor=amount,
                currency="KES",
                email=request.user.email or "",
                redirect_url="konvo://topup/return",
            )
        except card.CardError as exc:
            services.fail_topup(topup, str(exc))
            return Response(
                {"error": {"code": "card_error", "message": str(exc)}},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )
        except NotImplementedError as exc:
            services.fail_topup(topup, "Card provider not implemented")
            return Response(
                {"error": {"code": "not_implemented", "message": "Card payments coming soon"}},
                status=status.HTTP_501_NOT_IMPLEMENTED,
            )

        topup.provider_ref = session.get("checkout_id", "")
        topup.save(update_fields=["provider_ref"])
        return Response({"topup_id": str(topup.id), **session}, status=status.HTTP_201_CREATED)


class TopUpDetailView(generics.RetrieveAPIView):
    serializer_class = TopUpSerializer

    def get_queryset(self):
        return TopUp.objects.filter(user=self.request.user)


class MpesaCallbackView(APIView):
    """Safaricom server-to-server STK callback. Not JWT-authed."""

    permission_classes = (AllowAny,)
    authentication_classes = ()

    def post(self, request):
        # TODO: restrict by Safaricom source IPs in production.
        payload = request.data
        try:
            callback = payload["Body"]["stkCallback"]
        except (KeyError, TypeError):
            return Response(status=status.HTTP_400_BAD_REQUEST)

        checkout_id = callback.get("CheckoutRequestID", "")
        result_code = callback.get("ResultCode")

        try:
            topup = TopUp.objects.get(provider_ref=checkout_id)
        except TopUp.DoesNotExist:
            logger.warning("M-Pesa callback for unknown CheckoutRequestID %s", checkout_id)
            return Response(status=status.HTTP_200_OK)

        if result_code == 0:
            items = {i["Name"]: i["Value"] for i in callback.get("CallbackMetadata", {}).get("Item", [])}
            receipt = str(items.get("MpesaReceiptNumber", ""))
            services.complete_topup(
                topup,
                provider_ref=receipt or checkout_id,
                memo=f"M-Pesa {receipt}".strip(),
            )
        else:
            desc = callback.get("ResultDesc", "payment failed")
            services.fail_topup(topup, desc)

        return Response(status=status.HTTP_200_OK)


class CardWebhookView(APIView):
    """PSP server-to-server webhook. Signature verification in card.verify_webhook_signature."""

    permission_classes = (AllowAny,)
    authentication_classes = ()

    def post(self, request):
        signature = request.headers.get("X-PSP-Signature", "")
        if not card.verify_webhook_signature(request.body, signature):
            return Response(status=status.HTTP_401_UNAUTHORIZED)
        # TODO: map PSP event → complete_topup / fail_topup once PSP chosen.
        return Response(status=status.HTTP_200_OK)
