// ── Backend Configuration ────────────────────────────────────────────────────
// After deploying your Django backend to Render, replace this URL and token.
//
// BACKEND_URL : your Render service URL, e.g. https://findu-backend.onrender.com
// AUTH_TOKEN  : Django auth token — get it from POST /api/auth/login/
//               or leave blank to use unauthenticated requests (will fail on
//               protected endpoints unless you open permissions in Django).
// ─────────────────────────────────────────────────────────────────────────────
const BACKEND_URL = "https://YOUR-APP-NAME.onrender.com"; // ← CHANGE THIS
const AUTH_TOKEN  = "PASTE-YOUR-DJANGO-TOKEN-HERE";       // ← CHANGE THIS

// Helper: build full API URL
function apiUrl(path) {
  return `${BACKEND_URL}/api${path}`;
}

// Helper: standard auth + JSON headers
function authHeaders(extra = {}) {
  return {
    "Content-Type": "application/json",
    "Authorization": `Token ${AUTH_TOKEN}`,
    ...extra,
  };
}

const storageKey = "findu-admin-profiles-v1";
const scansKey = "findu-admin-scans-v1";

const state = {
  profiles: [],
  scans: [],
  editingId: null,
  pendingProfileImage: "",
  pendingFaceImages: [],
};


const nodes = {
  tabs: document.querySelectorAll(".tab"),
  panels: {
    dashboard: document.querySelector("#dashboardPanel"),
    profiles: document.querySelector("#profilesPanel"),
    add: document.querySelector("#addPanel"),
    analytics: document.querySelector("#analyticsPanel"),
  },
  totalProfiles: document.querySelector("#totalProfiles"),
  totalFaceImages: document.querySelector("#totalFaceImages"),
  totalScans: document.querySelector("#totalScans"),
  successRate: document.querySelector("#successRate"),
  recentProfiles: document.querySelector("#recentProfiles"),
  profileList: document.querySelector("#profileList"),
  searchInput: document.querySelector("#searchInput"),
  visibilityFilter: document.querySelector("#visibilityFilter"),
  personForm: document.querySelector("#personForm"),
  formTitle: document.querySelector("#formTitle"),
  formMessage: document.querySelector("#formMessage"),
  clearFormButton: document.querySelector("#clearFormButton"),
  name: document.querySelector("#name"),
  nickname: document.querySelector("#nickname"),
  organization: document.querySelector("#organization"),
  role: document.querySelector("#role"),
  bio: document.querySelector("#bio"),
  skills: document.querySelector("#skills"),
  socialLinks: document.querySelector("#socialLinks"),
  profileImage: document.querySelector("#profileImage"),
  faceImages: document.querySelector("#faceImages"),
  profilePreview: document.querySelector("#profilePreview"),
  facePreview: document.querySelector("#facePreview"),
  isSearchable: document.querySelector("#isSearchable"),
  enrollmentQuality: document.querySelector("#enrollmentQuality"),
  analyticsRecent: document.querySelector("#analyticsRecent"),
  exportButton: document.querySelector("#exportButton"),
  resetButton: document.querySelector("#resetButton"),
};

bindEvents();
bootstrap();

async function bootstrap() {
  await loadFromApi();
  await migrateLegacyLocalStorage();
  render();
}

function bindEvents() {
  nodes.tabs.forEach((tab) => {
    tab.addEventListener("click", () => selectTab(tab.dataset.tab));
  });
  document.querySelectorAll("[data-tab-jump]").forEach((button) => {
    button.addEventListener("click", () => selectTab(button.dataset.tabJump));
  });
  nodes.searchInput.addEventListener("input", renderProfiles);
  nodes.visibilityFilter.addEventListener("change", renderProfiles);
  nodes.clearFormButton.addEventListener("click", resetForm);
  nodes.exportButton.addEventListener("click", exportJson);
  nodes.resetButton.addEventListener("click", resetDemoData);
  nodes.profileImage.addEventListener("change", async (event) => {
    const file = event.target.files[0];
    state.pendingProfileImage = file ? await readFile(file) : "";
    renderPreviews();
  });
  nodes.faceImages.addEventListener("change", async (event) => {
    const files = Array.from(event.target.files).slice(0, 10);
    state.pendingFaceImages = await Promise.all(files.map(readFile));
    renderPreviews();
  });
  nodes.personForm.addEventListener("submit", savePerson);
}

async function loadFromApi() {
  try {
    // Load profiles from Django backend
    const profResp = await fetch(apiUrl("/profiles/"), {
      headers: authHeaders(),
    });
    if (profResp.ok) {
      const data = await profResp.json();
      // Django returns {count, results} or a plain array depending on pagination.
      state.profiles = Array.isArray(data) ? data : (data.results || []);
    }
    // Load analytics (scan events)
    const analyticsResp = await fetch(apiUrl("/analytics/"), {
      headers: authHeaders(),
    });
    if (analyticsResp.ok) {
      const analytics = await analyticsResp.json();
      state.scans = analytics.scans_by_result || [];
      // Store total scan count for dashboard
      state._totalScans = analytics.total_scans || 0;
      state._successRate = analytics.recognition_success_rate || 0;
    }
  } catch (err) {
    console.error("Failed to load from backend:", err);
  }
}

async function migrateLegacyLocalStorage() {
  // No-op: data lives in Django backend now.
}

function readLegacy(key) {
  try {
    return JSON.parse(localStorage.getItem(key)) || [];
  } catch {
    return [];
  }
}

function selectTab(name) {
  nodes.tabs.forEach((tab) => tab.classList.toggle("active", tab.dataset.tab === name));
  Object.entries(nodes.panels).forEach(([key, panel]) => {
    panel.classList.toggle("active", key === name);
  });
}

async function savePerson(event) {
  event.preventDefault();
  const existing = getExistingProfile();
  const faceImages = state.pendingFaceImages.length ? state.pendingFaceImages : existing?.faceImages || [];
  const profile = {
    id: state.editingId || crypto.randomUUID(),
    name: nodes.name.value.trim(),
    nickname: nodes.nickname.value.trim(),
    organization: nodes.organization.value.trim(),
    role: nodes.role.value.trim(),
    bio: nodes.bio.value.trim(),
    skills: parseSkills(nodes.skills.value),
    socialLinks: parseSocialLinks(nodes.socialLinks.value),
    profileImage: state.pendingProfileImage || existing?.profileImage || "",
    faceImages,
    isSearchable: nodes.isSearchable.checked,
    createdAt: existing?.createdAt || new Date().toISOString(),
    updatedAt: new Date().toISOString(),
  };

  if (!profile.name) {
    setMessage("Name is required.");
    return;
  }

  // Build multipart form for Django (it expects face_photo_uploads as files)
  const form = new FormData();
  form.append("name", profile.name);
  form.append("nickname", profile.nickname);
  form.append("organization", profile.organization);
  form.append("role", profile.role);
  form.append("bio", profile.bio);
  form.append("skills", JSON.stringify(profile.skills));
  form.append("social_links", JSON.stringify(profile.socialLinks));
  form.append("is_searchable", profile.isSearchable);

  // Attach face image files if newly selected
  if (state.pendingFaceImages.length) {
    for (const dataUrl of state.pendingFaceImages) {
      const blob = dataUrlToBlob(dataUrl);
      if (blob) form.append("face_photo_uploads", blob, "face.jpg");
    }
  }
  // Attach profile photo if newly selected
  if (state.pendingProfileImage) {
    const blob = dataUrlToBlob(state.pendingProfileImage);
    if (blob) form.append("profile_photo", blob, "profile.jpg");
  }

  const isEdit = Boolean(state.editingId);
  const url = isEdit
    ? apiUrl(`/profiles/${encodeURIComponent(existing.djangoId || state.editingId)}/`)
    : apiUrl("/profiles/");

  try {
    const resp = await fetch(url, {
      method: isEdit ? "PATCH" : "POST",
      headers: { Authorization: `Token ${AUTH_TOKEN}` }, // No Content-Type — browser sets it with boundary for FormData
      body: form,
    });
    if (!resp.ok) {
      const err = await resp.json().catch(() => ({}));
      setMessage(`Error: ${JSON.stringify(err)}`);
      return;
    }
  } catch (err) {
    setMessage(`Network error: ${err.message}`);
    return;
  }

  await loadFromApi();
  setMessage(profile.faceImages.length < 5 ? "Saved. Add 5+ face images for better recognition." : "Profile saved.");
  resetForm(false);
  render();
  selectTab("profiles");
}

function editProfile(id) {
  const profile = state.profiles.find((item) => item.id === id);
  if (!profile) return;
  state.editingId = id;
  state.pendingProfileImage = profile.profileImage || "";
  state.pendingFaceImages = profile.faceImages || [];
  nodes.formTitle.textContent = "Edit Person";
  nodes.name.value = profile.name || "";
  nodes.nickname.value = profile.nickname || "";
  nodes.organization.value = profile.organization || "";
  nodes.role.value = profile.role || "";
  nodes.bio.value = profile.bio || "";
  nodes.skills.value = (profile.skills || []).join(", ");
  nodes.socialLinks.value = (profile.socialLinks || []).map((link) => `${link.label}: ${link.url}`).join("\n");
  nodes.isSearchable.checked = profile.isSearchable !== false;
  renderPreviews();
  selectTab("add");
}

async function deleteProfile(id) {
  const profile = state.profiles.find((item) => item.id === id || item.djangoId === id);
  if (!profile) return;
  if (!window.confirm(`Delete ${profile.name}?`)) return;
  const djangoId = profile.djangoId || profile.id;
  try {
    await fetch(apiUrl(`/profiles/${encodeURIComponent(djangoId)}/`), {
      method: "DELETE",
      headers: authHeaders(),
    });
  } catch (err) {
    console.error("Delete failed:", err);
  }
  await loadFromApi();
  render();
}

function resetForm(clearMessage = true) {
  state.editingId = null;
  state.pendingProfileImage = "";
  state.pendingFaceImages = [];
  nodes.personForm.reset();
  nodes.isSearchable.checked = true;
  nodes.formTitle.textContent = "Add Person";
  nodes.profilePreview.innerHTML = "";
  nodes.facePreview.innerHTML = "";
  if (clearMessage) setMessage("");
}

function getExistingProfile() {
  return state.profiles.find((item) => item.id === state.editingId);
}

function render() {
  renderDashboard();
  renderProfiles();
  renderAnalytics();
}

function renderDashboard() {
  const totalFaceImages = state.profiles.reduce((total, profile) => total + (profile.face_photos?.length || profile.faceImages?.length || 0), 0);
  const successRate = state._successRate ?? 0;
  const totalScans = state._totalScans ?? 0;
  const successfulScans = Math.round((successRate / 100) * totalScans);
  nodes.totalProfiles.textContent = state.profiles.length;
  nodes.totalFaceImages.textContent = totalFaceImages;
  nodes.totalScans.textContent = totalScans;
  nodes.successRate.textContent = `${Math.round(successRate)}%`;
  const recent = [...state.profiles].sort((a, b) => new Date(b.created_at || b.createdAt) - new Date(a.created_at || a.createdAt)).slice(0, 3);
  nodes.recentProfiles.innerHTML = recent.length ? recent.map(profileCard).join("") : emptyState("No profiles yet. Add the first person from the admin panel.");
  bindProfileActions(nodes.recentProfiles);
}

function renderProfiles() {
  const query = nodes.searchInput.value.trim().toLowerCase();
  const visibility = nodes.visibilityFilter.value;
  const filtered = state.profiles.filter((profile) => {
    const text = [profile.name, profile.nickname, profile.organization, profile.role, profile.bio, ...(profile.skills || [])].join(" ").toLowerCase();
    const matchesQuery = !query || text.includes(query);
    const matchesVisibility = visibility === "all" || (visibility === "searchable" && profile.isSearchable) || (visibility === "hidden" && !profile.isSearchable);
    return matchesQuery && matchesVisibility;
  });
  nodes.profileList.innerHTML = filtered.length ? filtered.map(profileCard).join("") : emptyState("No matching profiles.");
  bindProfileActions(nodes.profileList);
}

function renderAnalytics() {
  const rows = state.profiles.map((profile) => {
    // Support both Django API field names and legacy local names
    const count = profile.face_photos?.length || profile.faceImages?.length || 0;
    const ready = count >= 5;
    return `<div class="quality-row"><span>${escapeHtml(profile.name)} <span class="muted">(${count}/10 face images)</span></span><span class="pill ${ready ? "" : "warning"}">${ready ? "Ready" : "Needs images"}</span></div>`;
  });
  nodes.enrollmentQuality.innerHTML = rows.length ? rows.join("") : emptyState("No enrollment data yet.");
  nodes.analyticsRecent.innerHTML = state.profiles.length
    ? [...state.profiles].sort((a, b) => new Date(b.created_at || b.createdAt) - new Date(a.created_at || a.createdAt)).slice(0, 5).map((profile) => `<div class="quality-row"><span>${escapeHtml(profile.name)}</span><span class="muted">${formatDate(profile.created_at || profile.createdAt)}</span></div>`).join("")
    : emptyState("No recently added profiles.");
}

function renderPreviews() {
  nodes.profilePreview.innerHTML = state.pendingProfileImage ? `<img alt="Profile preview" src="${state.pendingProfileImage}" />` : "";
  nodes.facePreview.innerHTML = state.pendingFaceImages.map((src, index) => `<img alt="Face preview ${index + 1}" src="${src}" />`).join("");
}

function profileCard(profile) {
  // Support both Django field names (snake_case) and legacy camelCase
  const faceCount = profile.face_photos?.length || profile.faceImages?.length || 0;
  const photoUrl = profile.profile_photo || profile.profileImage;
  const image = photoUrl ? `<img alt="${escapeHtml(profile.name)}" src="${photoUrl}" />` : initials(profile.name);
  const profileId = profile.djangoId || profile.id;
  return `
    <article class="profile-card">
      <div class="avatar">${image}</div>
      <div class="profile-main">
        <h3>${escapeHtml(profile.name)}</h3>
        <div class="profile-meta">
          ${profile.nickname ? `<span class="pill">${escapeHtml(profile.nickname)}</span>` : ""}
          ${profile.organization ? `<span class="pill">${escapeHtml(profile.organization)}</span>` : ""}
          ${profile.role ? `<span class="pill">${escapeHtml(profile.role)}</span>` : ""}
          <span class="pill ${(profile.is_searchable ?? profile.isSearchable) ? "" : "warning"}">${(profile.is_searchable ?? profile.isSearchable) ? "Searchable" : "Hidden"}</span>
          <span class="pill ${faceCount >= 5 ? "" : "warning"}">${faceCount}/10 face images</span>
        </div>
        ${profile.bio ? `<p class="muted">${escapeHtml(profile.bio)}</p>` : ""}
        <div class="chips">${(profile.skills || []).map((skill) => `<span class="chip">${escapeHtml(skill)}</span>`).join("")}</div>
        <div class="profile-links">${(profile.social_links || profile.socialLinks || []).map((link) => `<span class="muted">${escapeHtml(link.label)}: ${escapeHtml(link.url)}</span>`).join("")}</div>
      </div>
      <div class="profile-actions">
        <button class="button secondary" data-edit="${profileId}" type="button">Edit</button>
        <button class="button danger" data-delete="${profileId}" type="button">Delete</button>
      </div>
    </article>`;
}

function bindProfileActions(root) {
  root.querySelectorAll("[data-edit]").forEach((button) => button.addEventListener("click", () => editProfile(button.dataset.edit)));
  root.querySelectorAll("[data-delete]").forEach((button) => button.addEventListener("click", () => deleteProfile(button.dataset.delete)));
}

function parseSkills(value) {
  return value.split(",").map((item) => item.trim()).filter(Boolean);
}

function parseSocialLinks(value) {
  return value.split("\n").map((line) => line.trim()).filter(Boolean).map((line) => {
    if (!line.includes(":") || line.startsWith("http")) return { label: "Link", url: line };
    const [label, ...rest] = line.split(":");
    return { label: label.trim(), url: rest.join(":").trim() };
  });
}

function readFile(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result);
    reader.onerror = reject;
    reader.readAsDataURL(file);
  });
}

async function resetDemoData() {
  if (!window.confirm("Clear all profiles from the server? This cannot be undone.")) return;
  // We can only clear local state — bulk delete requires individual API calls.
  // Instead just reload from the backend.
  await loadFromApi();
  resetForm();
  render();
  setMessage("Reloaded from server. Use the Delete button to remove individual profiles.");
}

// Convert a base64 data URL to a Blob for multipart upload
function dataUrlToBlob(dataUrl) {
  if (!dataUrl || !dataUrl.startsWith("data:")) return null;
  const [header, b64] = dataUrl.split(",");
  const mime = header.match(/:(.*?);/)?.[1] || "image/jpeg";
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return new Blob([bytes], { type: mime });
}

function exportJson() {
  const blob = new Blob([JSON.stringify({ exportedAt: new Date().toISOString(), profiles: state.profiles, scans: state.scans }, null, 2)], { type: "application/json" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = "findu-admin-export.json";
  link.click();
  URL.revokeObjectURL(url);
}

function setMessage(message) {
  nodes.formMessage.textContent = message;
}

function emptyState(message) {
  return `<div class="empty">${escapeHtml(message)}</div>`;
}

function initials(name) {
  return escapeHtml(name.split(/\s+/).filter(Boolean).slice(0, 2).map((item) => item[0].toUpperCase()).join("") || "FU");
}

function formatDate(value) {
  return new Intl.DateTimeFormat(undefined, { day: "2-digit", month: "short", hour: "2-digit", minute: "2-digit" }).format(new Date(value));
}

function escapeHtml(value) {
  return String(value).replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;").replaceAll("'", "&#039;");
}
