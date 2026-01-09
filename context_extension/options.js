document.addEventListener('DOMContentLoaded', () => {
  // Load saved ID (if it exists)
  chrome.storage.local.get(['userId'], (result) => {
    if (result.userId) {
      document.getElementById('userId').value = result.userId;
    }
  });

  // Save ID Logic
  document.getElementById('save').addEventListener('click', () => {
    const userId = document.getElementById('userId').value.trim();
    if (userId) {
      // Save to Chrome Storage
      chrome.storage.local.set({ userId: userId }, () => {
        // Show success message
        const status = document.getElementById('status');
        status.style.display = 'block';
        setTimeout(() => { status.style.display = 'none'; }, 2000);
      });
    }
  });
});