from datetime import date, timedelta
from django.utils import timezone
from accounts.models import CustomUser, BusinessProfile, Client
from invoices.models import Invoice
from subscriptions.limits import check_can_create_invoice

CASES = [  # email number, tier, invoices this month, temp limits tier
    (20, "free", 3, ""),
    (21, "starter", 9, ""),
    (22, "starter", 10, ""),
    (23, "starter", 10, "pro"),
    (24, "starter", 30, ""),
    (25, "pro", 50, ""),
]
for n, tier, count, temp in CASES:
    email = f"test+sim{n}@invoicor.com"
    CustomUser.objects.filter(email=email).delete()
    u = CustomUser.objects.create_user(email=email, password="Test1234!")
    u.tier = tier
    if temp:
        u.temp_limits_tier = temp
        u.temp_limits_until = timezone.now() + timedelta(days=7)
    u.save()
    BusinessProfile.objects.create(user=u, is_default=True, company_name=f"Sim {n} Studio",
                                   default_currency="EUR", default_language="en")
    c = Client.objects.create(user=u, company_name="Acme BV", email="acme@example.com")
    for i in range(count):
        Invoice.objects.create(user=u, client=c, invoice_number=f"INV-{i+1:05d}",
                               issue_date=date.today(), due_date=date.today() + timedelta(days=14))
    ok, err, usage = check_can_create_invoice(u)
    print(email, tier, temp or "-", "allowed" if ok else "BLOCKED", usage["invoices_this_month"],
          usage["invoices_monthly_limit"], usage["invoices_total"], usage["invoices_lifetime_limit"])
