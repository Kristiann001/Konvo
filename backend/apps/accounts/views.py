import re

import phonenumbers
from django.core.cache import cache
from django.db import transaction
from rest_framework import status
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.tokens import RefreshToken

from .models import User
from .serializers import UserSerializer

OTP_CACHE_PREFIX = "otp:"
OTP_RESEND_PREFIX = "otp_resend:"
OTP_MAX_ATTEMPTS = 5


def normalize_phone(raw: str) -> str:
    """Normalize to E.164. Raises ValueError on invalid input."""
    try:
        parsed = phonenumbers.parse(raw, None)
    except phonenumbers.NumberParseException as exc:
        raise ValueError("Invalid phone number") from exc
    if not phonenumbers.is_valid_number(parsed):
        raise ValueError("Invalid phone number")
    return phonenumbers.format_number(parsed, phonenumbers.PhoneNumberFormat.E164)


def _otp_key(phone: str) -> str:
    return f"{OTP_CACHE_PREFIX}{phone}"


class OtpRequestView(APIView):
    permission_classes = (AllowAny,)
    throttle_scope = "anon"

    def post(self, request):
        phone_raw = request.data.get("phone", "")
        try:
            phone = normalize_phone(phone_raw)
        except ValueError:
            return Response(
                {"error": {"code": "invalid_phone", "message": "Invalid phone number"}},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if cache.get(f"{OTP_RESEND_PREFIX}{phone}"):
            return Response(
                {"error": {"code": "resend_too_soon", "message": "Please wait before requesting another code"}},
                status=status.HTTP_429_TOO_MANY_REQUESTS,
            )

        code = f"{__import__('secrets').randbelow(1_000_000):06d}"
        cache.set(_otp_key(phone), code, timeout=300)
        cache.set(f"{OTP_RESEND_PREFIX}{phone}", True, timeout=60)

        # TODO: send `code` via SMS provider (see docs/05-integrations.md).
        # In DEBUG, log it so development works without SMS credits.
        if __import__("django.conf", fromlist=["settings"]).settings.DEBUG:
            import logging
            logging.getLogger("konvo.otp").warning("OTP for %s: %s", phone, code)

        # Generic response — do not reveal whether the number is registered.
        return Response({"expires_in": 300}, status=status.HTTP_202_ACCEPTED)


class OtpVerifyView(APIView):
    permission_classes = (AllowAny,)
    throttle_scope = "anon"

    def post(self, request):
        phone_raw = request.data.get("phone", "")
        code = str(request.data.get("code", "")).strip()
        try:
            phone = normalize_phone(phone_raw)
        except ValueError:
            return Response(
                {"error": {"code": "invalid_phone", "message": "Invalid phone number"}},
                status=status.HTTP_400_BAD_REQUEST,
            )

        key = _otp_key(phone)
        stored = cache.get(key)
        if stored is None:
            return Response(
                {"error": {"code": "otp_expired", "message": "Code expired or not requested"}},
                status=status.HTTP_410_GONE,
            )

        attempts_key = f"{key}:attempts"
        attempts = cache.get(attempts_key, 0)
        if attempts >= OTP_MAX_ATTEMPTS:
            cache.delete(key)
            cache.delete(attempts_key)
            return Response(
                {"error": {"code": "otp_too_many_attempts", "message": "Too many attempts. Request a new code."}},
                status=status.HTTP_429_TOO_MANY_REQUESTS,
            )

        # Constant-time-ish compare
        if not re.fullmatch(r"\d{6}", code) or code != stored:
            cache.set(attempts_key, attempts + 1, timeout=300)
            return Response(
                {"error": {"code": "otp_invalid", "message": "Incorrect code"}},
                status=status.HTTP_400_BAD_REQUEST,
            )

        cache.delete(key)
        cache.delete(attempts_key)
        cache.delete(f"{OTP_RESEND_PREFIX}{phone}")

        with transaction.atomic():
            user, created = User.objects.get_or_create(phone=phone)
            if not user.is_active:
                return Response(
                    {"error": {"code": "account_disabled", "message": "Account disabled"}},
                    status=status.HTTP_403_FORBIDDEN,
                )
            user.is_phone_verified = True
            user.save(update_fields=["is_phone_verified"])

        refresh = RefreshToken.for_user(user)
        return Response(
            {
                "access": str(refresh.access_token),
                "refresh": str(refresh),
                "user": UserSerializer(user).data,
            }
        )
