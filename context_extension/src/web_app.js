import { initializeApp } from 'firebase/app';
import { getAuth, onAuthStateChanged, signOut, GoogleAuthProvider, signInWithPopup } from 'firebase/auth';
import { getFirestore, collection, getDocs, query, where, orderBy, doc, updateDoc, deleteDoc, setDoc } from 'firebase/firestore';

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
let editingLink = null;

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
    modal: document.getElementById('modal-container'),
    btnCloseModal: document.getElementById('btn-close-modal'),
    btnSaveEdit: document.getElementById('btn-save-edit'),
    btnDeleteLink: document.getElementById('btn-delete-link'),
    editTitle: document.getElementById('edit-title'),
    editUrl: document.getElementById('edit-url'),
    editTags: document.getElementById('edit-tags'),
    editNotes: document.getElementById('edit-notes'),
    btnNewFolder: document.getElementById('btn-new-folder')
};

// --- AUTH ---
async function handleLogin() {
    const provider = new GoogleAuthProvider();
    try {
        await signInWithPopup(auth, provider);
    } catch (e) {
        console.error("Login failed:", e);
    }
}

async function handleLogout() {
    await signOut(auth);
    window.close(); // Close tab on logout if opened from extension
}

onAuthStateChanged(auth, (user) => {
    if (user) {
        currentUser = user;
        ui.authOverlay.classList.add('hidden');
        ui.userEmail.textContent = user.email;
        ui.userAvatar.textContent = user.email[0].toUpperCase();
        loadFolders();
    } else {
        currentUser = null;
        ui.authOverlay.classList.remove('hidden');
    }
});

// --- DATA ---
async function loadFolders() {
    if (!currentUser) return;
    const q = query(collection(db, "users", currentUser.uid, "v2_folders"), where("deletedAt", "==", null));
    const snap = await getDocs(q);
    allFolders = snap.docs.map(d => d.data());

    // Ensure 'Inbox' exists in the list for UI
    if (!allFolders.find(f => f.id === 'inbox')) {
        allFolders.unshift({ id: 'inbox', title: 'Inbox', color: 0xFF6C63FF });
    }

    renderFolders();
    loadLinks(activeFolderId);
}

async function loadLinks(folderId) {
    if (!currentUser) return;
    activeFolderId = folderId;
    const folder = allFolders.find(f => f.id === folderId);
    ui.folderTitle.textContent = folder ? folder.title : 'Folders';

    const q = query(
        collection(db, "users", currentUser.uid, "v2_links"),
        where("folderId", "==", folderId),
        where("deletedAt", "==", null),
        orderBy("createdAt", "desc")
    );
    const snap = await getDocs(q);
    allLinks = snap.docs.map(d => ({ ...d.data(), id: d.id }));
    ui.linkCount.textContent = `${allLinks.length} links`;
    renderLinks(allLinks);
}

async function createNewFolder() {
    const name = prompt("Enter folder name:");
    if (!name || !currentUser) return;

    const id = Date.now().toString();
    const folderData = {
        id, title: name, parentId: 'root', color: 0xFFFFC107,
        createdAt: new Date().toISOString(), updatedAt: new Date().toISOString(), deletedAt: null
    };
    await setDoc(doc(db, "users", currentUser.uid, "v2_folders", id), folderData);
    loadFolders();
}

// --- RENDERING ---
function renderFolders() {
    ui.folderList.innerHTML = '';
    allFolders.forEach(f => {
        const el = document.createElement('div');
        el.className = `folder-item ${f.id === activeFolderId ? 'selected' : ''}`;

        let hexColor = '#FFC107';
        if (f.color) {
            let rawHex = f.color.toString(16);
            hexColor = '#' + (rawHex.length >= 6 ? rawHex.slice(-6) : rawHex.padStart(6, '0'));
        }

        el.innerHTML = `<span style="color:${hexColor}">📁</span> <span>${f.title}</span>`;
        el.onclick = () => {
            document.querySelectorAll('.folder-item').forEach(i => i.classList.remove('selected'));
            el.classList.add('selected');
            loadLinks(f.id);
        };
        ui.folderList.appendChild(el);
    });
}

function renderLinks(links) {
    ui.linksGrid.innerHTML = '';
    links.forEach(l => {
        const card = document.createElement('div');
        card.className = 'link-card';

        const imagePart = l.imageUrl
            ? `<div class="card-image"><img src="${l.imageUrl}" alt="Preview"></div>`
            : `<div class="card-image" style="display:flex; align-items:center; justify-content:center; opacity:0.2;">
           <svg width="48" height="48" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"/><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"/></svg>
         </div>`;

        const tagsPart = (l.tags && l.tags.length)
            ? `<div class="card-tags">${l.tags.map(t => `<span class="tag-chip">#${t}</span>`).join('')}</div>`
            : '';

        card.innerHTML = `
      ${imagePart}
      <div class="card-title">${l.title || 'Untitled'}</div>
      <div class="card-domain">${l.domain || l.url}</div>
      ${tagsPart}
    `;

        card.onclick = (e) => {
            if (e.target.tagName !== 'BUTTON') openEditModal(l);
        };
        ui.linksGrid.appendChild(card);
    });
}

// --- INTERACTORS ---
function openEditModal(link) {
    editingLink = link;
    ui.editTitle.value = link.title || '';
    ui.editUrl.value = link.url || '';
    ui.editTags.value = (link.tags || []).join(', ');
    ui.editNotes.value = link.notes || '';
    ui.modal.classList.remove('hidden');
}

async function saveEdit() {
    if (!editingLink || !currentUser) return;
    const tagsArr = ui.editTags.value.split(',').map(t => t.trim().toLowerCase()).filter(t => t);
    const updates = {
        title: ui.editTitle.value,
        tags: tagsArr,
        notes: ui.editNotes.value,
        updatedAt: new Date().toISOString()
    };

    await updateDoc(doc(db, "users", currentUser.uid, "v2_links", editingLink.id), updates);
    ui.modal.classList.add('hidden');
    loadLinks(activeFolderId);
}

async function deleteLink() {
    if (!editingLink || !currentUser || !confirm("Delete this link?")) return;
    await updateDoc(doc(db, "users", currentUser.uid, "v2_links", editingLink.id), {
        deletedAt: new Date().toISOString()
    });
    ui.modal.classList.add('hidden');
    loadLinks(activeFolderId);
}

// --- SEARCH ---
ui.searchField.oninput = (e) => {
    const term = e.target.value.toLowerCase();
    const filtered = allLinks.filter(l =>
        (l.title && l.title.toLowerCase().includes(term)) ||
        (l.url && l.url.toLowerCase().includes(term)) ||
        (l.tags && l.tags.some(t => t.toLowerCase().includes(term)))
    );
    renderLinks(filtered);
};

// --- EVENTS ---
ui.btnLogin.onclick = handleLogin;
ui.btnCloseModal.onclick = () => ui.modal.classList.add('hidden');
ui.btnSaveEdit.onclick = saveEdit;
ui.btnDeleteLink.onclick = deleteLink;
ui.btnNewFolder.onclick = createNewFolder;

// Init
console.log("Dashboard initialized");
