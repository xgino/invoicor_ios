from onboarding.models import OnboardingFlow
OnboardingFlow.objects.filter(pk=1).update(is_active=False); print("flow active:", OnboardingFlow.objects.get(pk=1).is_active)
