from .base import ProviderError, ProviderNotConfigured

# Registry: provider.kind → adapter class.
# Add concrete adapters here once the provider's API docs are available:
#   ADAPTERS[Provider.Kind.REST_DIAL] = QatarComRestAdapter
#   ADAPTERS[Provider.Kind.SIP_TRUNK] = SipTrunkAdapter
ADAPTERS = {}


def get_provider():
    from ..models import Provider

    provider = Provider.objects.filter(is_active=True).first()
    if provider is None:
        raise ProviderNotConfigured("No active telephony provider configured")
    if provider.health_status == Provider.HealthStatus.DOWN:
        raise ProviderError("Telephony provider is down")
    return provider


def get_adapter(provider):
    adapter_cls = ADAPTERS.get(provider.kind)
    if adapter_cls is None:
        raise ProviderNotConfigured(
            f"No adapter implemented for provider kind '{provider.kind}'"
        )
    return adapter_cls(provider.credentials)
