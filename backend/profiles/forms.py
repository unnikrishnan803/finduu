from django import forms

from profiles.models import PersonProfile


class PersonProfileAdminForm(forms.ModelForm):
    skills_text = forms.CharField(
        label="Skills",
        required=False,
        widget=forms.Textarea(attrs={"rows": 3}),
        help_text="Comma-separated, for example: Flutter, Django, AI",
    )
    social_links_text = forms.CharField(
        label="Social links",
        required=False,
        widget=forms.Textarea(attrs={"rows": 4}),
        help_text="One per line. Use either URL or Label: URL.",
    )

    class Meta:
        model = PersonProfile
        fields = [
            "profile_photo",
            "name",
            "nickname",
            "bio",
            "organization",
            "role",
            "is_active",
            "is_searchable",
        ]

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        if self.instance.pk:
            self.fields["skills_text"].initial = ", ".join(self.instance.skills or [])
            self.fields["social_links_text"].initial = self._format_social_links(
                self.instance.social_links or []
            )

    def save(self, commit=True):
        instance = super().save(commit=False)
        instance.skills = self._parse_skills(self.cleaned_data.get("skills_text", ""))
        instance.social_links = self._parse_social_links(
            self.cleaned_data.get("social_links_text", "")
        )
        if commit:
            instance.save()
            self.save_m2m()
        return instance

    def _parse_skills(self, value: str) -> list[str]:
        return [item.strip() for item in value.split(",") if item.strip()]

    def _parse_social_links(self, value: str) -> list[dict[str, str]]:
        links = []
        for line in value.splitlines():
            line = line.strip()
            if not line:
                continue
            if ":" in line and not line.startswith(("http://", "https://")):
                label, url = line.split(":", 1)
                links.append({"label": label.strip(), "url": url.strip()})
            else:
                links.append({"label": "Link", "url": line})
        return links

    def _format_social_links(self, links) -> str:
        lines = []
        for link in links:
            if isinstance(link, dict):
                label = link.get("label", "Link")
                url = link.get("url", "")
                lines.append(f"{label}: {url}" if url else label)
            else:
                lines.append(str(link))
        return "\n".join(lines)
