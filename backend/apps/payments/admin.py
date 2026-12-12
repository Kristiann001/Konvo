from django.contrib import admin

from .models import TopUp


@admin.register(TopUp)
class TopUpAdmin(admin.ModelAdmin):
    list_display = ("user", "method", "amount_minor", "status", "provider_ref", "created_at", "completed_at")
    list_filter = ("method", "status")
    search_fields = ("user__phone", "provider_ref", "mpesa_phone")
    readonly_fields = ("created_at", "completed_at")
    actions = ["mark_completed_manual"]

    @admin.action(description="Manually mark selected top-ups completed (credits wallet)")
    def mark_completed_manual(self, request, queryset):
        from apps.wallet import services as wallet_services

        for topup in queryset.filter(status=TopUp.Status.PENDING):
            wallet_services.credit(
                topup.user,
                topup.amount_minor,
                entry_type="topup",
                reference_type="topup",
                reference_id=topup.id,
                idempotency_key=f"topup:{topup.id}:credit",
                memo=f"Manual completion of {topup.method} top-up",
            )
            topup.status = TopUp.Status.COMPLETED
            from django.utils import timezone

            topup.completed_at = timezone.now()
            topup.save(update_fields=["status", "completed_at"])
