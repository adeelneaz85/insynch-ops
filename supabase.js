import React, { useState, useEffect } from 'react';
import { getSession, supabase } from './lib/supabase';
import Login from './pages/Login';
import ExecutiveView from './pages/ExecutiveView';
import BillingView from './pages/BillingView';
import './App.css';

export default function App() {
  const [session, setSession] = useState(null);
  const [loading, setLoading] = useState(true);
  const [role, setRole] = useState('billing'); // 'executive' | 'billing' | 'admin'
  const [view, setView] = useState('executive'); // toggle between views

  useEffect(() => {
    getSession().then(s => { setSession(s); setLoading(false); });
    const { data: { subscription } } = supabase.auth.onAuthStateChange((_e, s) => setSession(s));
    return () => subscription.unsubscribe();
  }, []);

  if (loading) return (
    <div className="splash">
      <div className="splash-logo">
        <svg width="56" height="56" viewBox="0 0 44 44" fill="none">
          <circle cx="8" cy="22" r="3.2" fill="#7d3cbb"/>
          <path d="M5.2 25.5 Q6.5 32 8 34 Q9.5 32 10.8 25.5 Q9.5 24 8 24.3 Q6.5 24 5.2 25.5Z" fill="#7d3cbb"/>
          <circle cx="20" cy="14" r="3.8" fill="#1a2e4a"/>
          <path d="M15.5 19.5 Q17.5 29 20 32 Q22.5 29 24.5 19.5 Q22.5 18 20 18.3 Q17.5 18 15.5 19.5Z" fill="#1a2e4a"/>
          <circle cx="34" cy="10" r="4.2" fill="#27ae60"/>
          <path d="M29.5 15.5 Q31.5 25 34 28 Q36.5 25 38.5 15.5 Q36.5 14 34 14.3 Q31.5 14 29.5 15.5Z" fill="#27ae60"/>
        </svg>
        <div className="splash-title">InSynch <span>HEALTH</span></div>
      </div>
      <div className="splash-sub">Loading…</div>
    </div>
  );

  if (!session) return <Login onLogin={(r) => setRole(r)} />;

  return (
    <div className="app-root">
      {/* View toggle bar */}
      <div className="view-toggle">
        <button className={view === 'executive' ? 'vt-btn active' : 'vt-btn'} onClick={() => setView('executive')}>
          📱 Executive
        </button>
        <button className={view === 'billing' ? 'vt-btn active' : 'vt-btn'} onClick={() => setView('billing')}>
          🖥️ Billing Ops
        </button>
      </div>
      {view === 'executive' ? <ExecutiveView /> : <BillingView />}
    </div>
  );
}
