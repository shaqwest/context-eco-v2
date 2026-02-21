import { initializeApp } from 'firebase/app';
import { getAuth, GoogleAuthProvider, signInWithCredential, onAuthStateChanged, signOut } from 'firebase/auth';
import { getFirestore, collection, doc, setDoc, getDocs, query, where, addDoc } from 'firebase/firestore';

// --- CONFIGURATION ---
const firebaseConfig = {
  apiKey: "AIzaSyDbApsobqAAUOudI5i32OAXGuaaQzGW-g4",
  authDomain: "context-app-hq.firebaseapp.com",
  projectId: "context-app-hq",
  storageBucket: "context-app-hq.firebasestorage.app",
  messagingSenderId: "967020247278",
  appId: "1:967020247278:web:30089575de022c244fdbff"
};

const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getFirestore(app);

// --- ICONS ---
const ICONS = {
  about: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="M12 16v-4"/><path d="M12 8h.01"/></svg>',
  help: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="M9.09 9a3 3 0 0 1 5.83 1c0 2-3 3-3 3"/><path d="M12 17h.01"/></svg>',
  shield: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/><path d="m9 12 2 2 4-4"/></svg>',
  link: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"/><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"/></svg>',
  mail: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="20" height="16" x="2" y="4" rx="2"/><path d="m22 7-8.97 5.7a1.94 1.94 0 0 1-2.06 0L2 7"/></svg>',
  chevron: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m9 18 6-6-6-6"/></svg>'
};

// --- STATE ---
let currentUser = null;
let capturedDesc = "";
let capturedImage = "";
let capturedDomain = "";
let currentMode = "single";
let destMode = "existing";
let tags = [];
let suggestedTags = [];
let knownTags = [];
let openTabs = [];
let selectedTabIds = new Set();
let allFolders = [];
let selectedFolderId = 'inbox';
let selectedFolderName = 'Inbox';
let settingsPage = "menu";

// --- UI REFERENCES ---
const ui = {
  authOverlay: document.getElementById('auth-overlay'),
  btnGoogleLogin: document.getElementById('btn-google-login'),
  mainContent: document.querySelector('.view-container'),
  toggleContainer: document.getElementById('mode-toggle'),
  togglePill: document.querySelector('.toggle-pill'),
  toggleOptions: document.querySelectorAll('.toggle-option'),
  viewSingle: document.getElementById('section-single'),
  viewBatch: document.getElementById('section-batch'),
  inputTitle: document.getElementById('input-title'),
  inputTags: document.getElementById('input-tags'),
  inputDesc: document.getElementById('input-desc'),
  inputNewFolder: document.getElementById('input-new-folder'),
  tagContainer: document.getElementById('tag-container'),
  tagSuggestions: document.getElementById('tag-suggestions'),
  tabList: document.getElementById('tab-list'),
  tabCount: document.getElementById('tab-count-badge'),
  btnRefresh: document.getElementById('btn-refresh'),
  folderTrigger: document.getElementById('folder-trigger'),
  folderDisplay: document.getElementById('folder-name-display'),
  saveBtn: document.getElementById('btn-save'),
  saveBtnText: document.querySelector('#btn-save span'),
  status: document.getElementById('status-msg'),
  picker: document.getElementById('view-picker'),
  pickerList: document.getElementById('folder-list'),
  pickerBack: document.getElementById('btn-back-picker'),
  pickerSelect: document.getElementById('btn-select-current'),
  breadcrumbs: document.getElementById('breadcrumbs'),
  btnCreateFolder: document.getElementById('btn-create-folder'),
  createFolderBar: document.getElementById('create-folder-bar'),
  inputCreateFolder: document.getElementById('input-create-folder'),
  btnConfirmCreate: document.getElementById('btn-confirm-create'),
  btnCancelCreate: document.getElementById('btn-cancel-create'),
  btnOpenSettings: document.getElementById('btn-options'),
  viewSettings: document.getElementById('view-settings'),
  settingsBack: document.getElementById('btn-back-settings'),
  settingsTitle: document.getElementById('settings-title'),
  settingsContent: document.getElementById('settings-content'),
  pickerSearch: document.getElementById('input-picker-search')
};

// --- INITIALIZATION ---
async function init() {
  onAuthStateChanged(auth, (user) => {
    if (user) {
      currentUser = user;
      showAppUI();
    } else {
      currentUser = null;
      showLoginUI();
    }
  });

  const result = await chrome.storage.local.get(['lastUsedFolderId', 'lastUsedFolderName', 'knownTags']);
  knownTags = result.knownTags || [];

  if (result.lastUsedFolderId) {
    selectedFolderId = result.lastUsedFolderId;
    selectedFolderName = result.lastUsedFolderName || "Inbox";
    ui.folderDisplay.textContent = selectedFolderName;
  }

  ui.btnGoogleLogin.addEventListener('click', signIn);
  setupEventListeners();
  captureTabWithMetadata();
  renderSuggestions();
}

function showLoginUI() {
  ui.authOverlay.classList.remove('hidden');
  ui.mainContent.classList.add('hidden');
}

function showAppUI() {
  ui.authOverlay.classList.add('hidden');
  ui.mainContent.classList.remove('hidden');
  ui.saveBtn.disabled = false;
  // Clear any leftover status messages (e.g. "Connecting...")
  ui.status.textContent = "";
  ui.status.style.color = "";
  if (ui.viewSettings.classList.contains('active')) renderSettingsMenu();
  // Re-capture metadata now that user is authenticated
  captureTabWithMetadata();
}

// --- AUTH ---
async function signIn() {
  ui.status.textContent = "Connecting...";
  chrome.identity.getAuthToken({ interactive: true }, async function (token) {
    if (chrome.runtime.lastError || !token) {
      console.error(chrome.runtime.lastError);
      ui.status.textContent = "Login Failed";
      return;
    }
    const credential = GoogleAuthProvider.credential(null, token);
    try {
      await signInWithCredential(auth, credential);
    } catch (error) {
      console.error(error);
      ui.status.textContent = "Auth Error";
    }
  });
}

function handleSignOut() {
  signOut(auth);
  chrome.identity.getAuthToken({ interactive: false }, function (token) {
    if (token) chrome.identity.removeCachedAuthToken({ token: token }, function () { });
  });
}

// --- UI LOGIC ---
function updateModeUI() {
  const isBatch = currentMode === 'batch';

  // 1. Animate Pill
  ui.togglePill.style.left = isBatch ? 'calc(50% - 4px)' : '4px'; // Adjusted logic
  ui.toggleOptions.forEach(opt => opt.classList.toggle('active', opt.dataset.mode === currentMode));

  // 2. Strict View Swapping (Prevents Leaking)
  if (isBatch) {
    ui.viewSingle.classList.remove('active');
    ui.viewBatch.classList.add('active');

    // Explicit safety
    ui.viewSingle.style.display = 'none';
    ui.viewBatch.style.display = 'block';

    loadBatchTabs();
    ui.saveBtnText.textContent = `Save ${selectedTabIds.size} Tabs`;
  } else {
    ui.viewBatch.classList.remove('active');
    ui.viewSingle.classList.add('active');

    // Explicit safety
    ui.viewBatch.style.display = 'none';
    ui.viewSingle.style.display = 'block';

    // Clear batch data to prevent ghosts
    ui.tabList.innerHTML = '';
    ui.saveBtnText.textContent = "Save Link";
  }
}

// --- FOLDERS ---
async function loadFolders() {
  if (!currentUser) return;
  ui.pickerList.innerHTML = '<div class="loading-spinner"></div>';
  ui.pickerSearch.value = "";
  try {
    const foldersRef = collection(db, "users", currentUser.uid, "v2_folders");
    const q = query(foldersRef, where("deletedAt", "==", null));
    const snap = await getDocs(q);

    allFolders = [];
    snap.forEach(docSnap => {
      allFolders.push(docSnap.data());
    });

    renderFolderList();
  } catch (e) {
    console.error(e);
    ui.pickerList.innerHTML = 'Error loading folders';
  }
}

function renderFolderList(query = "") {
  ui.pickerList.innerHTML = '';
  const filtered = allFolders.filter(f =>
    f.title.toLowerCase().includes(query.toLowerCase())
  );

  if (filtered.length === 0) {
    ui.pickerList.innerHTML = `<div style="padding:24px; text-align:center; color:var(--text-secondary); opacity: 0.6;">
      No folders found ${query ? `matching "${query}"` : ""}
    </div>`;
    return;
  }

  filtered.forEach(f => {
    const el = document.createElement('div');
    el.className = `folder-item ${f.id === selectedFolderId ? 'selected' : ''}`;

    // Fix color logic for ARGB (Flutter) vs RGB (CSS)
    let hexColor = '#FFC107'; // Standard Folder Yellow
    if (f.color && f.color !== 0) {
      let rawHex = f.color.toString(16);
      // If it's AARRGGBB (8 chars), take RRGGBB (last 6)
      // If it's RRGGBB (6 chars), take it all
      hexColor = '#' + (rawHex.length >= 6 ? rawHex.slice(-6) : rawHex.padStart(6, '0'));
    }

    el.innerHTML = `
        <div class="folder-content" style="flex:1; display:flex; align-items:center; gap:12px;">
          <span class="folder-icon" style="color: ${hexColor}; font-size: 18px;">📁</span>
          <span class="folder-name">${f.title}</span>
        </div>
      `;
    el.onclick = () => {
      selectedFolderId = f.id;
      selectedFolderName = f.title;
      ui.folderDisplay.textContent = selectedFolderName;
      ui.picker.classList.remove('active');
      chrome.storage.local.set({ lastUsedFolderId: selectedFolderId, lastUsedFolderName: selectedFolderName });
    };
    ui.pickerList.appendChild(el);
  });
}

async function createNewFolder() {
  const title = ui.inputCreateFolder.value.trim();
  if (!title || !currentUser) return;

  const folderId = Date.now().toString();
  const folderData = {
    id: folderId,
    title: title,
    parentId: 'root',
    color: 0xFFFFC107, // Material Yellow
    createdAt: new Date().toISOString(),
    updatedAt: new Date().toISOString(),
    deletedAt: null
  };

  try {
    ui.btnConfirmCreate.disabled = true;
    await setDoc(doc(db, "users", currentUser.uid, "v2_folders", folderId), folderData);
    ui.inputCreateFolder.value = "";
    ui.createFolderBar.classList.add('hidden');
    await loadFolders();
  } catch (e) {
    console.error("Error creating folder:", e);
    alert("Failed to create folder");
  } finally {
    ui.btnConfirmCreate.disabled = false;
  }
}

function renderBreadcrumbs() {
  // Breadcrumbs removed in favor of flat searchable selector
  ui.breadcrumbs.innerHTML = '';
}

// --- TABS & BATCH ---
const SYNONYMS = {
  'yt': 'youtube',
  'youtube': 'yt',
  'twt': 'twitter',
  'twitter': 'twt',
  'fb': 'facebook',
  'facebook': 'fb',
  'gh': 'github',
  'github': 'gh'
};

const DOMAIN_MAP = {
  'youtube.com': ['video', 'youtube'],
  'm.youtube.com': ['video', 'youtube'],
  'vimeo.com': ['video'],
  'github.com': ['code', 'github'],
  'stackoverflow.com': ['code', 'help'],
  'reddit.com': ['community', 'social'],
  'twitter.com': ['social', 'twitter'],
  'x.com': ['social', 'twitter'],
  'medium.com': ['article', 'reading'],
  'dev.to': ['article', 'code']
};

function getAutoSuggestions(domain, title) {
  let suggestions = new Set();

  // 1. Domain matches
  for (const [key, tgs] of Object.entries(DOMAIN_MAP)) {
    if (domain.includes(key)) tgs.forEach(t => suggestions.add(t));
  }

  // 2. Keyword matches in title
  const keywords = {
    'tutorial': 'learning',
    'guide': 'learning',
    'recipe': 'food',
    'news': 'news',
    'course': 'learning',
    'documentation': 'docs'
  };

  const lowerTitle = title.toLowerCase();
  for (const [kw, tg] of Object.entries(keywords)) {
    if (lowerTitle.includes(kw)) suggestions.add(tg);
  }

  // 3. Synonym/Alias normalization based on knownTags
  let finalSuggestions = Array.from(suggestions).map(s => {
    // Check if user already uses a known synonym
    for (const [syn, orig] of Object.entries(SYNONYMS)) {
      if (s === orig && knownTags.includes(syn)) return syn;
    }
    return s;
  });

  return [...new Set(finalSuggestions)].filter(s => !tags.includes(s));
}

function captureTabWithMetadata() {
  const container = document.getElementById('image-preview-container');
  if (container) {
    container.classList.remove('hidden');
    container.innerHTML = '<div style="padding:12px; color:#666; font-size:12px; text-align:center;">Looking for page preview...</div>';
  }

  chrome.tabs.query({ active: true, currentWindow: true }, (tabs) => {
    const tab = tabs[0];
    if (tab && tab.url) {
      ui.inputTitle.value = tab.title;
      capturedUrl = tab.url;

      try {
        const urlObj = new URL(tab.url);
        capturedDomain = urlObj.hostname;
      } catch (e) {
        capturedDomain = "";
      }

      chrome.scripting.executeScript({
        target: { tabId: tab.id },
        func: () => {
          const getMeta = (name) => document.querySelector(`meta[name="${name}"], meta[property="${name}"]`)?.content || "";
          return {
            description: getMeta("description") || getMeta("og:description"),
            image: getMeta("og:image") || getMeta("twitter:image"),
            siteName: getMeta("og:site_name")
          };
        }
      }, (res) => {
        // Handle runtime errors (e.g., restricted pages like chrome://)
        if (chrome.runtime.lastError) {
          console.log("Script injection failed:", chrome.runtime.lastError);
          if (container) container.innerHTML = '<div style="padding:8px; color:#999; font-size:11px; text-align:center;">Could not access page metadata</div>';
          return;
        }

        if (res && res[0]?.result) {
          const data = res[0].result;
          capturedDesc = data.description;
          capturedImage = data.image;
          // If we didn't get a domain from URL, try site_name
          if (!capturedDomain && data.siteName) capturedDomain = data.siteName;

          if (capturedDesc) ui.inputDesc.value = capturedDesc;

          // Check for duplicates after capturing URL
          checkDuplicate(capturedUrl);

          // Auto-tagging suggestions
          suggestedTags = getAutoSuggestions(capturedDomain, tab.title);
          renderSuggestions();

          // Update UI to show image preview if available
          if (capturedImage) {
            showImagePreview(capturedImage);
          } else {
            if (container) container.innerHTML = '<div style="padding:12px; background:#f5f5f5; border-radius:8px; color:#888; font-size:12px; text-align:center;">No preview image found</div>';
          }
        } else {
          if (container) container.innerHTML = '<div style="padding:12px; background:#f5f5f5; border-radius:8px; color:#888; font-size:12px; text-align:center;">No preview available</div>';
        }
      });
    }
  });
}

async function checkDuplicate(url) {
  if (!currentUser || !url) return;
  try {
    const linksRef = collection(db, "users", currentUser.uid, "v2_links");
    const q = query(linksRef, where("url", "==", url), where("deletedAt", "==", null));
    const snap = await getDocs(q);

    if (!snap.empty) {
      ui.status.textContent = "⚠️ Link already exists!";
      ui.status.style.color = "#ff9800";
    }
  } catch (e) {
    console.error("Duplicate check failed", e);
  }
}

function showImagePreview(imageUrl) {
  const container = document.getElementById('image-preview-container');
  if (container && imageUrl) {
    const img = document.createElement('img');
    img.src = imageUrl;
    img.className = 'preview-image';
    img.style.cssText = 'width:100%; height:120px; object-fit:cover; border-radius:8px; margin-bottom:12px;';
    img.onerror = () => {
      container.innerHTML = '<div style="padding:12px; background:rgba(255,255,255,0.05); border-radius:8px; color:#888; font-size:12px; text-align:center;">Image failed to load</div>';
    };
    container.innerHTML = '';
    container.appendChild(img);
    container.classList.remove('hidden');
  }
}

function loadBatchTabs() {
  ui.tabList.innerHTML = '<div class="loading-spinner"></div>';
  chrome.tabs.query({ currentWindow: true }, (tabs) => {
    openTabs = tabs.filter(t => t.url && !t.url.startsWith('chrome'));
    ui.tabList.innerHTML = '';
    selectedTabIds.clear();
    openTabs.forEach(tab => {
      selectedTabIds.add(tab.id);
      const el = document.createElement('div');
      el.className = 'tab-item';
      el.innerHTML = `<input type="checkbox" class="tab-checkbox" checked><img class="tab-favicon" src="${tab.favIconUrl || 'icons/icon16.png'}"><span class="tab-title">${tab.title}</span>`;
      const checkbox = el.querySelector('input');
      el.onclick = (e) => {
        if (e.target !== checkbox) checkbox.checked = !checkbox.checked;
        if (checkbox.checked) selectedTabIds.add(tab.id);
        else selectedTabIds.delete(tab.id);
        updateBatchButton();
      };
      ui.tabList.appendChild(el);
    });
    updateBatchButton();
  });
}

function updateBatchButton() {
  ui.tabCount.textContent = `${selectedTabIds.size} selected`;
  ui.saveBtnText.textContent = `Save ${selectedTabIds.size} Tabs`;
  ui.saveBtn.disabled = selectedTabIds.size === 0;
}

// --- TAGS ---
function addTag(text) {
  const clean = text.trim().toLowerCase();
  if (clean && !tags.includes(clean)) {
    tags.push(clean);
    renderTagsUI();
  }
}
function removeTag(text) {
  tags = tags.filter(t => t !== text);
  // If it was a suggested tag, put it back in suggestedTags
  // We can re-check suggestions based on domain/title
  captureTabWithMetadata();
  renderTagsUI();
}
function renderTagsUI() {
  const existing = ui.tagContainer.querySelectorAll('.tag');
  existing.forEach(e => e.remove());
  tags.forEach(tag => {
    const el = document.createElement('span'); el.className = 'tag';
    el.innerHTML = `${tag} <span class="tag-remove">×</span>`;
    el.querySelector('span').onclick = () => removeTag(tag);
    ui.tagContainer.insertBefore(el, ui.inputTags);
  });
}
function renderSuggestions() {
  let box = document.getElementById('tag-suggestions');
  if (!box) { box = document.createElement('div'); box.id = 'tag-suggestions'; ui.tagSuggestions.appendChild(box); }
  const val = ui.inputTags.value.toLowerCase();

  // 1. Combine knownTags matching with auto-suggestedTags
  const matches = knownTags.filter(t => t.includes(val) && !tags.includes(t)).slice(0, 5);

  // 2. Add suggestedTags (limited to a reasonable number, e.g., 6)
  let count = 0;
  suggestedTags.forEach(st => {
    if (count < 6 && !matches.includes(st) && !tags.includes(st)) {
      matches.push(st);
      count++;
    }
  });

  box.innerHTML = '';
  if (matches.length === 0) return;

  // Header/Label
  const header = document.createElement('div');
  header.className = 'suggestions-header';
  header.textContent = val ? 'MATCHING TAGS' : 'SUGGESTED TAGS';
  box.appendChild(header);

  // Scrollable Row
  const row = document.createElement('div');
  row.className = 'suggestions-row';

  matches.forEach(t => {
    const el = document.createElement('span');
    el.className = 'tag suggestion';
    el.textContent = `#${t}`;
    el.onclick = () => {
      addTag(t);
      ui.inputTags.value = '';
      renderSuggestions();
    };
    row.appendChild(el);
  });
  box.appendChild(row);
}

// --- SAVE ---
async function handleSave() {
  if (!currentUser) return;
  const pendingTag = ui.inputTags.value.trim();
  if (pendingTag) addTag(pendingTag);
  ui.saveBtn.disabled = true;
  ui.saveBtnText.textContent = "Saving...";
  try {
    let targetFolderId = selectedFolderId;
    const now = new Date().toISOString();
    const itemsToSave = [];
    const createLink = (title, url, image = "", domain = "") => {
      const linkId = Date.now().toString() + Math.floor(Math.random() * 1000);
      return {
        ref: doc(db, "users", currentUser.uid, "v2_links", linkId),
        data: {
          id: linkId,
          title: title,
          url: url,
          folderId: targetFolderId,
          tags: tags,
          description: ui.inputDesc.value,
          imageUrl: image,
          domain: domain,
          createdAt: now,
          updatedAt: now,
          deletedAt: null
        }
      };
    };
    if (currentMode === 'single') {
      itemsToSave.push(createLink(ui.inputTitle.value, capturedUrl, capturedImage, capturedDomain));
    } else {
      openTabs.forEach(tab => {
        // For batch tabs, we don't have scraped metadata easily without opening them
        // So we default to empty image/domain for now, or could try to parse domain from URL
        let domain = "";
        try { domain = new URL(tab.url).hostname; } catch (e) { }
        if (selectedTabIds.has(tab.id)) itemsToSave.push(createLink(tab.title, tab.url, "", domain));
      });
    }
    await Promise.all(itemsToSave.map(item => setDoc(item.ref, item.data)));
    let updatedKnown = [...new Set([...knownTags, ...tags])];
    chrome.storage.local.set({ lastUsedFolderId: targetFolderId, knownTags: updatedKnown });
    ui.status.textContent = "Saved! 🚀"; ui.status.style.color = "#00bcd4"; setTimeout(() => window.close(), 1000);
  } catch (e) {
    console.error(e); ui.status.textContent = "Error: " + e.message; ui.status.style.color = "#ff5252"; ui.saveBtn.disabled = false;
  }
}

// --- SETTINGS ---
function renderSettingsMenu() {
  ui.settingsTitle.textContent = "Settings";
  const userItem = currentUser
    ? buildSettingsItem('profile', currentUser.email || 'User', ICONS.about)
    : `<div class="settings-item" id="btn-login-trigger"><div class="settings-label" style="color:var(--primary-color)">Sign in</div></div>`;
  ui.settingsContent.innerHTML = `<div class="settings-section-title">Account</div>${userItem}<div class="settings-section-title">General</div>${buildSettingsItem('help', 'Help', ICONS.help)}`;
  const items = ui.settingsContent.querySelectorAll('.settings-item[data-page]');
  items.forEach(item => item.addEventListener('click', () => renderSettingsPage(item.dataset.page)));
  const loginTrigger = document.getElementById('btn-login-trigger');
  if (loginTrigger) loginTrigger.addEventListener('click', signIn);
}
function buildSettingsItem(pageKey, label, iconSvg) {
  return `<div class="settings-item" data-page="${pageKey}"><div class="settings-label"><span style="color:#666">${iconSvg}</span> ${label}</div><span class="settings-arrow">${ICONS.chevron}</span></div>`;
}
function renderSettingsPage(page) {
  settingsPage = page;
  ui.settingsContent.innerHTML = '';
  if (page === 'profile') {
    ui.settingsTitle.textContent = "Profile";
    ui.settingsContent.innerHTML = `<div class="settings-text" style="text-align:center"><p><strong>${currentUser?.email}</strong></p><button id="btn-do-logout" class="btn-primary" style="background:var(--danger-color); margin-top:16px;">Log Out</button></div>`;
    document.getElementById('btn-do-logout').onclick = () => { handleSignOut(); ui.viewSettings.classList.remove('active'); };
  } else if (page === 'help') {
    ui.settingsTitle.textContent = "Help";
    ui.settingsContent.innerHTML = `<div class="settings-text"><p>Save links to your Context V2 cloud database.</p></div>`;
  }
}

// --- EVENTS ---
function setupEventListeners() {
  ui.btnOpenSettings.onclick = () => { ui.viewSettings.classList.add('active'); settingsPage = 'menu'; renderSettingsMenu(); };
  ui.settingsBack.onclick = () => { if (settingsPage === 'menu') ui.viewSettings.classList.remove('active'); else { settingsPage = 'menu'; renderSettingsMenu(); } };
  ui.toggleContainer.addEventListener('click', (e) => {
    const target = e.target.closest('.toggle-option');
    if (!target) return;
    currentMode = target.dataset.mode;
    updateModeUI();
  });
  ui.btnRefresh.onclick = () => loadBatchTabs();
  ui.folderTrigger.onclick = () => {
    loadFolders();
    ui.picker.classList.add('active');
  };
  ui.pickerBack.onclick = () => { ui.picker.classList.remove('active'); };
  ui.pickerSelect.onclick = () => { ui.folderDisplay.textContent = selectedFolderName; ui.picker.classList.remove('active'); };

  // Folder Creation UI
  ui.btnCreateFolder.onclick = () => {
    ui.createFolderBar.classList.remove('hidden');
    ui.inputCreateFolder.focus();
  };
  ui.btnCancelCreate.onclick = () => {
    ui.createFolderBar.classList.add('hidden');
    ui.inputCreateFolder.value = "";
  };
  ui.btnConfirmCreate.onclick = createNewFolder;
  ui.inputCreateFolder.onkeydown = (e) => {
    if (e.key === 'Enter') createNewFolder();
  };

  ui.inputTags.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === ',') { e.preventDefault(); addTag(ui.inputTags.value); ui.inputTags.value = ''; renderSuggestions(); } });
  ui.inputTags.addEventListener('input', renderSuggestions);
  ui.pickerSearch.addEventListener('input', (e) => renderFolderList(e.target.value));
  ui.saveBtn.onclick = handleSave;
}

init();