from rest_framework import generics
from rest_framework.response import Response
from rest_framework.views import APIView

from . import services
from .models import LedgerEntry
from .serializers import LedgerEntrySerializer


class WalletBalanceView(APIView):
    def get(self, request):
        return Response(
            {
                "balance_minor": services.balance_of(request.user),
                "currency": "KES",
            }
        )


class TransactionListView(generics.ListAPIView):
    serializer_class = LedgerEntrySerializer

    def get_queryset(self):
        wallet = services.get_or_create_wallet(self.request.user)
        qs = LedgerEntry.objects.filter(wallet=wallet)
        entry_type = self.request.query_params.get("type")
        if entry_type:
            qs = qs.filter(entry_type=entry_type)
        return qs
