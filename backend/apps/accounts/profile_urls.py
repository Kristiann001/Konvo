from django.urls import path

from .profile_views import MeView

urlpatterns = [
    path("", MeView.as_view(), name="me"),
]
