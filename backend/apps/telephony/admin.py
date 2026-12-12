from django.contrib import admin

from .models import CallSession, Provider


@admin.register(Provider)
class ProviderAdmin(admin.ModelAdmin):
    list_display = ("name", "kind", "is_active", "health_status")
    list_filter = ("kind", "is_active", "health_status")


@admin.register(CallSession)
class CallSessionAdmin(admin.ModelAdmin):
    list_display = ("user", "to_number", "provider", "status", "duration_seconds", "billed_minor", "created_at")
    list_filter = ("status", "provider")
    search_fields = ("user__phone", "to_number", "provider_call_id")
    readonly_fields = [f.name for f in CallSession._meta.fields]

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False
