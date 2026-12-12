from django.contrib import admin
from django.urls import include, path
from rest_framework_simplejwt.views import (
    TokenObtainPairView,
    TokenRefreshView,
)

urlpatterns = [
    path("admin/", admin.site.urls),
    path("api/v1/auth/", include("apps.accounts.urls")),
    path("api/v1/me/", include("apps.accounts.profile_urls")),
    path("api/v1/wallet/", include("apps.wallet.urls")),
    path("api/v1/payments/", include("apps.payments.urls")),
    path("api/v1/rates/", include("apps.rates.urls")),
    path("api/v1/telephony/", include("apps.telephony.urls")),
    path("api/token/", TokenObtainPairView.as_view(), name="token_obtain_pair"),
    path("api/token/refresh/", TokenRefreshView.as_view(), name="token_refresh"),
]
