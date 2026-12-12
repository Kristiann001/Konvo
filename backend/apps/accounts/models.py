from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    """User identified primarily by phone number (E.164)."""

    username = None
    phone = models.CharField(max_length=20, unique=True, db_index=True)
    email = models.EmailField(blank=True, null=True)
    name = models.CharField(max_length=120, blank=True)
    is_phone_verified = models.BooleanField(default=False)

    USERNAME_FIELD = "phone"
    REQUIRED_FIELDS = []

    class Meta:
        ordering = ["-date_joined"]

    def __str__(self):
        return f"{self.name or 'User'} ({self.phone})"
