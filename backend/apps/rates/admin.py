from django.contrib import admin

from .models import ProviderCostRate, RateCard


@admin.register(RateCard)
class RateCardAdmin(admin.ModelAdmin):
    list_display = ("destination_prefix", "retail_rate_minor", "label", "is_active", "effective_from")
    list_filter = ("is_active",)
    search_fields = ("destination_prefix", "label")


@admin.register(ProviderCostRate)
class ProviderCostRateAdmin(admin.ModelAdmin):
    list_display = ("provider", "destination_prefix", "cost_rate_minor", "effective_from")
    list_filter = ("provider",)
