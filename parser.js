* { box-sizing: border-box; margin: 0; padding: 0; -webkit-tap-highlight-color: transparent; }
body { font-family: 'Segoe UI', Arial, sans-serif; background: #F0F4F8; }
.app-root { min-height: 100vh; }
.splash { min-height: 100vh; display: flex; flex-direction: column; align-items: center; justify-content: center; background: linear-gradient(135deg, #0d1e33, #1a2e4a); }
.splash-logo { display: flex; align-items: center; gap: 14px; margin-bottom: 16px; }
.splash-title { font-size: 28px; font-weight: 800; color: #2e86de; }
.splash-title span { color: #27ae60; letter-spacing: 3px; }
.splash-sub { font-size: 13px; color: #8fa8c8; }
.view-toggle { background: #fff; display: flex; border-bottom: 1px solid #E2E8F0; padding: 0 16px; }
.vt-btn { padding: 10px 20px; border: none; border-bottom: 3px solid transparent; background: transparent; color: #94A3B8; font-size: 13px; font-weight: 600; cursor: pointer; transition: all .15s; font-family: inherit; }
.vt-btn.active { color: #2e86de; border-bottom-color: #2e86de; }
::-webkit-scrollbar { width: 4px; height: 4px; }
::-webkit-scrollbar-thumb { background: #CBD5E1; border-radius: 3px; }
