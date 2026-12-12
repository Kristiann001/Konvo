from .models import ProviderCostRate, RateCard


def digits_only(e164: str) -> str:
    return "".join(ch for ch in e164 if ch.isdigit())


def resolve_rate(e164: str) -> RateCard | None:
    """Longest-prefix match on the destination digits."""
    digits = digits_only(e164)
    qs = RateCard.objects.filter(is_active=True).order_by("-destination_prefix")
    for rate in qs:
        if digits.startswith(rate.destination_prefix):
            return rate
    # Fallback: shortest catch-all prefix (e.g. "254" or "0")
    return qs.filter(destination_prefix__in=["254", "0"]).first()


def resolve_cost_rate(provider, e164: str) -> ProviderCostRate | None:
    digits = digits_only(e164)
    qs = (
        ProviderCostRate.objects.filter(provider=provider)
        .order_by("-destination_prefix")
    )
    for rate in qs:
        if digits.startswith(rate.destination_prefix):
            return rate
    return None
