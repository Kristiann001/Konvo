from django.contrib import admin

from .models import User


@admin.register(User)
class UserAdmin(admin.ModelAdmin):
    list_display = ("phone", "name", "email", "is_active", "is_phone_verified", "date_joined")
    search_fields = ("phone", "name", "email")
    list_filter = ("is_active", "is_phone_verified")
