from django.urls import path

from .views import CallDetailView, CallListView, EndCallView, InitiateCallView

urlpatterns = [
    path("calls/", CallListView.as_view(), name="call-list"),
    path("calls/initiate/", InitiateCallView.as_view(), name="call-initiate"),
    path("calls/<uuid:pk>/", CallDetailView.as_view(), name="call-detail"),
    path("calls/<uuid:pk>/end/", EndCallView.as_view(), name="call-end"),
]
