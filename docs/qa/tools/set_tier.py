import os
from accounts.models import CustomUser
u = CustomUser.objects.get(email="test+sim22@invoicor.com"); u.tier = os.environ.get("TIER", "starter"); u.save(); print("tier", u.tier)
