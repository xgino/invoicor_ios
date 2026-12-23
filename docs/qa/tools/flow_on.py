from onboarding.models import OnboardingFlow
OnboardingFlow.objects.filter(pk=1).update(is_active=True); print("flow active:", OnboardingFlow.objects.get(pk=1).is_active)
