import { initializeApp } from 'firebase/app';
import { getAuth, onAuthStateChanged, signOut, GoogleAuthProvider, signInWithPopup } from 'firebase/auth';
import { getFirestore, collection, getDocs, onSnapshot, query, where, orderBy, doc, updateDoc, deleteDoc, setDoc, writeBatch } from 'firebase/firestore';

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

// --- STATE ---
let currentUser = null;
let allFolders = [];
let allLinks = [];
let activeFolderId = 'inbox';
let searchQuery = '';
let showingTrash = false;

// --- DOM ELEMENTS ---
const ui = {
    authOverlay: document.getElementById('auth-overlay'),
    btnLogin: document.getElementById('btn-login'),
    folderList: document.getElementById('folder-list'),
    linksGrid: document.getElementById('links-grid'),
    folderTitle: document.getElementById('current-folder-title'),
    linkCount: document.getElementById('link-count'),
    userEmail: document.querySelector('.user-email'),
    userAvatar: document.querySelector('.avatar'),
    searchField: document.getElementById('link-search'),

    // Edit Modal
    modal: document.getElementById('modal-container'),
    btnCloseModal: document.getElementById('btn-close-modal'),
    btnSaveEdit: document.getElementById('btn-save-edit'),
    btnDeleteLink: document.getElementById('btn-delete-link'),
    editTitle: document.getElementById('edit-title'),
    editUrl: document.getElementById('edit-url'),
    editTags: document.getElementById('edit-tags'),
    editNotes: document.getElementById('edit-notes'),
    editFolderSelect: document.getElementById('edit-folder-select'),

    // Create Modal
    createModal: document.getElementById('create-link-modal'),
    btnOpenCreate: document.getElementById('btn-new-link'),
    btnCloseCreate: document.getElementById('btn-close-create-modal'),
    btnConfirmCreate: document.getElementById('btn-confirm-create'),
    createUrl: document.getElementById('create-url'),
    createTitle: document.getElementById('create-title'),
    createFolderSelect: document.getElementById('create-folder-select'),

    btnNewFolder: document.getElementById('btn-new-folder'),
    btnTrash: document.getElementById('btn-trash')
};

// --- AUTH ---
onAuthStateChanged(auth, (user) => {
    if (user) {
        currentUser = user;
        ui.authOverlay.classList.add('hidden');
        ui.userEmail.textContent = user.email;
        ui.userAvatar.textContent = user.email[0].toUpperCase();
        startMasterSync();
    } else {
        currentUser = null;
        ui.authOverlay.classList.remove('hidden');
    }
});

ui.btnLogin.onclick = async () => {
    const provider = new GoogleAuthProvider();
    try { await signInWithPopup(auth, provider); } catch (e) { console.error(e); }
};

// --- SYNC ---
function startMasterSync() {
    // Sync Folders
    const fq = query(collection(db, "users", currentUser.uid, "v2_folders"), where("deletedAt", "==", null));
    onSnapshot(fq, (snap) => {
        allFolders = snap.docs.map(d => d.data());
        if (!allFolders.find(f => f.id === 'inbox')) {
            allFolders.push({ id: 'inbox', title: 'Inbox', color: 0xFF6C63FF });
        }
        renderFolders();
        populateFolderSelects();
        applyFilter();
    });

    // Sync ALL Links (including potentially deleted ones for Trash view)
    const lq = collection(db, "users", currentUser.uid, "v2_links");
    onSnapshot(lq, (snap) => {
        allLinks = snap.docs.map(d => ({ ...d.data(), id: d.id }));
        applyFilter();
    });
}

function populateFolderSelects() {
    const options = allFolders
        .sort((a, b) => a.title.localeCompare(b.title))
        .map(f => `<option value="${f.id}">${f.title}</option>`)
        .join('');
    ui.editFolderSelect.innerHTML = options;
    ui.createFolderSelect.innerHTML = options;
}

function applyFilter() {
    let filtered = allLinks;

    if (showingTrash) {
        filtered = allLinks.filter(l => l.deletedAt !== null);
        ui.folderTitle.textContent = "Trash Bin";
    } else {
        filtered = allLinks.filter(l => l.deletedAt === null);
        if (searchQuery) {
            const term = searchQuery.toLowerCase();
            filtered = filtered.filter(l =>
                (l.title && l.title.toLowerCase().includes(term)) ||
                (l.url && l.url.toLowerCase().includes(term)) ||
                (l.tags && l.tags.some(t => t.toLowerCase().includes(term)))
            );
            ui.folderTitle.textContent = `Search: "${searchQuery}"`;
        } else {
            filtered = filtered.filter(l => l.folderId === (activeFolderId || 'inbox'));
            const folder = allFolders.find(f => f.id === activeFolderId);
            ui.folderTitle.textContent = folder ? folder.title : 'Inbox';
        }
    }

    filtered.sort((a, b) => new Date(b.createdAt || 0) - new Date(a.createdAt || 0));
    ui.linkCount.textContent = `${filtered.length} links`;
    renderLinks(filtered);
}

// --- FOLDERS ---
async function createNewFolder() {
    const name = prompt("New Folder Name:");
    if (!name) return;
    const id = Date.now().toString();
    const folderData = {
        id, title: name, parentId: 'root',
        color: 0xFF636CFF,
        iconCodePoint: 61515, // Icons.folder_rounded
        itemsCount: 0,
        description: '',
        tags: [],
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
        deletedAt: null
    };
    await setDoc(doc(db, "users", currentUser.uid, "v2_folders", id), folderData);
}

function renderFolders() {
    ui.folderList.innerHTML = '';
    // Ensure Inbox is always there and visible
    const foldersToRender = [...allFolders].sort((a, b) => {
        if (a.id === 'inbox') return -1;
        if (b.id === 'inbox') return 1;
        return a.title.localeCompare(b.title);
    });

    foldersToRender.forEach(f => {
        const el = document.createElement('div');
        el.className = `folder-item ${f.id === activeFolderId && !searchQuery && !showingTrash ? 'selected' : ''}`;

        let hexColor = '#636CFF';
        if (f.color) {
            let rawHex = f.color.toString(16);
            hexColor = '#' + (rawHex.length >= 6 ? rawHex.slice(-6) : rawHex.padStart(6, '0'));
        }

        el.innerHTML = `<span style="color:${hexColor}">📁</span> <span>${f.title}</span>`;
        el.onclick = () => {
            searchQuery = '';
            showingTrash = false;
            ui.searchField.value = '';
            activeFolderId = f.id;
            applyFilter();
            renderFolders();
            ui.btnTrash.classList.remove('selected');
        };
        ui.folderList.appendChild(el);
    });
}

// --- LINKS ---
function renderLinks(links) {
    ui.linksGrid.innerHTML = '';
    if (links.length === 0) {
        ui.linksGrid.innerHTML = `<div class="empty-state">${showingTrash ? 'Trash is empty' : 'Nothing found.'}</div>`;
        return;
    }

    links.forEach(l => {
        const card = document.createElement('div');
        card.className = 'link-card';

        let displayDomain = '';
        try {
            if (l.url) {
                const urlObj = new URL(l.url.startsWith('http') ? l.url : `https://${l.url}`);
                displayDomain = l.domain || urlObj.hostname;
            }
        } catch (e) {
            displayDomain = l.domain || 'Link';
        }

        const imagePart = l.imageUrl ? `<div class="card-image"><img src="${l.imageUrl}"></div>` : '';
        const tagsPart = (l.tags && l.tags.length) ? `<div class="card-tags">${l.tags.map(t => `<span class="tag-chip">#${t}</span>`).join('')}</div>` : '';

        card.innerHTML = `
      <div class="card-header">
        <div class="card-domain">${displayDomain}</div>
        <button class="btn-link-menu" title="Options">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <circle cx="12" cy="12" r="1"></circle>
            <circle cx="12" cy="5" r="1"></circle>
            <circle cx="12" cy="19" r="1"></circle>
          </svg>
        </button>
      </div>
      ${imagePart}
      <div class="card-info">
        <div class="card-title">${l.title || 'Untitled Link'}</div>
        ${tagsPart}
      </div>
    `;

        card.onclick = (e) => {
            if (e.target.closest('.btn-link-menu')) {
                openEditModal(l);
            } else if (l.url) {
                const targetUrl = l.url.startsWith('http') ? l.url : `https://${l.url}`;
                window.open(targetUrl, '_blank');
            }
        };

        ui.linksGrid.appendChild(card);
    });
}

function openEditModal(link) {
    const m = ui;
    m.editTitle.value = link.title || '';
    m.editUrl.value = link.url || '';
    m.editTags.value = (link.tags || []).join(', ');
    m.editNotes.value = link.description || '';
    m.editFolderSelect.value = link.folderId || 'inbox';

    m.modal.classList.remove('hidden');

    // Update Delete button text if in Trash
    m.btnDeleteLink.textContent = showingTrash ? "Delete Permanently" : "Move to Trash";

    m.btnSaveEdit.onclick = async () => {
        const tagsArr = m.editTags.value.split(',').map(t => t.trim().toLowerCase()).filter(t => t);
        await updateDoc(doc(db, "users", currentUser.uid, "v2_links", link.id), {
            title: m.editTitle.value,
            url: m.editUrl.value,
            folderId: m.editFolderSelect.value,
            tags: tagsArr,
            description: m.editNotes.value,
            updatedAt: new Date().toISOString(),
            deletedAt: null // Restore if it was in trash
        });
        m.modal.classList.add('hidden');
    };

    m.btnDeleteLink.onclick = async () => {
        if (showingTrash) {
            if (confirm("Permanently delete this link? This cannot be undone.")) {
                await deleteDoc(doc(db, "users", currentUser.uid, "v2_links", link.id));
                m.modal.classList.add('hidden');
            }
        } else {
            await updateDoc(doc(db, "users", currentUser.uid, "v2_links", link.id), {
                deletedAt: new Date().toISOString()
            });
            m.modal.classList.add('hidden');
        }
    };
}

// --- CREATE LINK ---
ui.btnOpenCreate.onclick = () => {
    ui.createUrl.value = '';
    ui.createTitle.value = '';
    ui.createFolderSelect.value = activeFolderId || 'inbox';
    ui.createModal.classList.remove('hidden');
};

ui.btnConfirmCreate.onclick = async () => {
    const url = ui.createUrl.value.trim();
    if (!url) return;

    const id = Date.now().toString();
    const linkData = {
        id,
        url,
        title: ui.createTitle.value.trim() || url,
        folderId: ui.createFolderSelect.value,
        domain: '',
        description: '',
        imageUrl: '',
        tags: [],
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
        deletedAt: null
    };

    await setDoc(doc(db, "users", currentUser.uid, "v2_links", id), linkData);
    ui.createModal.classList.add('hidden');
};

// --- EVENTS ---
ui.btnCloseModal.onclick = () => ui.modal.classList.add('hidden');
ui.btnCloseCreate.onclick = () => ui.createModal.classList.add('hidden');
ui.btnNewFolder.onclick = createNewFolder;
ui.btnTrash.onclick = () => {
    showingTrash = true;
    searchQuery = '';
    activeFolderId = null;
    ui.btnTrash.classList.add('selected');
    renderFolders();
    applyFilter();
};

ui.searchField.oninput = (e) => {
    searchQuery = e.target.value.trim();
    showingTrash = false;
    ui.btnTrash.classList.remove('selected');
    applyFilter();
};
