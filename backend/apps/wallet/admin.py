from django.contrib import admin

from .models import LedgerEntry, Wallet


class LedgerEntryInline(admin.TabularInline):
    model = LedgerEntry
    extra = 0
    readonly_fields = ("entry_type", "amount_minor", "balance_after_minor", "created_at")
    can_delete = False
    ordering = ("-created_at",)


@admin.register(Wallet)
class WalletAdmin(admin.ModelAdmin):
    list_display = ("user", "balance_minor", "currency", "updated_at")
    search_fields = ("user__phone", "user__name")
    readonly_fields = ("balance_minor",)
    inlines = [LedgerEntryInline]


@admin.register(LedgerEntry)
class LedgerEntryAdmin(admin.ModelAdmin):
    list_display = ("wallet", "entry_type", "amount_minor", "balance_after_minor", "created_at")
    list_filter = ("entry_type",)
    search_fields = ("wallet__user__phone", "memo", "idempotency_key")
    readonly_fields = [f.name for f in LedgerEntry._meta.fields]

    def has_add_permission(self, request):
        return False  # ledger is written by services only

    def has_change_permission(self, request, obj=None):
        return False  # immutable
