from datetime import timedelta
from django.utils import timezone
from accounts.models import CustomUser, BusinessProfile
from onboarding.models import OnboardingFlow
from onboarding.rules import make_active

# Existing customers for the update test (A/B): set up the way 1.6.6 left them.
for n in (30, 34, 36):
    email = f"test+sim{n}@invoicor.com"
    CustomUser.objects.filter(email=email).delete()
    u = CustomUser.objects.create_user(email=email, password="Test1234!")
    BusinessProfile.objects.create(user=u, is_default=True, company_name=f"Sim {n} Bakkerij",
        default_currency="EUR", default_language="nl", default_template="modern",
        default_tax_rate="21.00", default_payment_terms="Betaling binnen 30 dagen", default_due_days=30,
        address_line_1="Kerkstraat 1", city="Breda", postal_code="4811 AA", country="Netherlands")
    print("seeded", email)
# New customers (C) must not exist yet.
for n in (31, 35, 37):
    CustomUser.objects.filter(email=f"test+sim{n}@invoicor.com").delete()

# H: the local onboarding active (only this local database).
flow = OnboardingFlow.objects.order_by("id").first()
print("flow", flow.pk, flow.name, "active:", flow.is_active)
if not flow.is_active:
    make_active(flow, None)
    flow.refresh_from_db()
    print("now active:", flow.is_active)
