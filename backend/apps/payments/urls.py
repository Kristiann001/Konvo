from django.urls import path

from .views import (
    CardCheckoutView,
    CardWebhookView,
    MpesaCallbackView,
    MpesaStkView,
    TopUpDetailView,
)

urlpatterns = [
    path("mpesa/stk/", MpesaStkView.as_view(), name="mpesa-stk"),
    path("card/checkout/", CardCheckoutView.as_view(), name="card-checkout"),
    path("webhooks/mpesa/", MpesaCallbackView.as_view(), name="mpesa-callback"),
    path("webhooks/card/", CardWebhookView.as_view(), name="card-webhook"),
    path("<uuid:pk>/", TopUpDetailView.as_view(), name="topup-detail"),
]
