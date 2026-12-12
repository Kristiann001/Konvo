from dataclasses import dataclass
from decimal import Decimal
from typing import Optional, Protocol


@dataclass
class ProviderCall:
    provider_call_id: str
    session_info: dict  # provider-specific data the client needs (SDP answer, SIP creds, etc.)


@dataclass
class CDR:
    provider_call_id: str
    duration_seconds: int
    answered: bool
    cost_minor: Optional[int] = None
    end_reason: str = ""


class TelephonyProvider(Protocol):
    """Interface every minutes-provider adapter must implement.

    See docs/05-integrations.md §4 for the questions to answer before
    implementing a concrete provider.
    """

    def check_balance(self) -> Decimal:
        """Remaining wholesale credit with the provider (KES)."""
        ...

    def initiate_call(self, to_e164: str, max_seconds: int) -> ProviderCall:
        """Start a call to `to_e164`, capped at `max_seconds`."""
        ...

    def fetch_cdr(self, provider_call_id: str) -> Optional[CDR]:
        """Poll for the call detail record. None if not yet available."""
        ...

    def estimate_cost(self, destination_digits: str, seconds: int) -> Decimal:
        """Wholesale cost estimate in KES for margin reporting."""
        ...


class ProviderNotConfigured(Exception):
    pass


class ProviderError(Exception):
    pass
