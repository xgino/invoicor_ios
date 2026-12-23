from onboarding.models import OnboardingStep
s = OnboardingStep.objects.filter(flow_id=1).order_by("order").first()
if not s.title.endswith(" [API]"):
    OnboardingStep.objects.filter(pk=s.pk).update(title=s.title + " [API]")
print("first step:", OnboardingStep.objects.get(pk=s.pk).title)
