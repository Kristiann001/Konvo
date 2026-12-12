from django.urls import path

from .views import TransactionListView, WalletBalanceView

urlpatterns = [
    path("", WalletBalanceView.as_view(), name="wallet-balance"),
    path("transactions/", TransactionListView.as_view(), name="wallet-transactions"),
]
