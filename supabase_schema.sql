import React, { useState, useEffect } from 'react';
import { getAllReports, getReport, saveUpload, deleteReport, signOut } from '../lib/supabase';
import { parseAllFiles } from '../lib/parser';

const C = { blue:'#2e86de', green:'#27ae60', amber:'#D97706', red:'#DC2626', purple:'#7C3AED', teal:'#0891B2', navy:'#001F3F' };
const fmt = (n) => typeof n === 'number' ? (n >= 1000 ? '$'+(n/1000).toFixed(1)+'K' : '$'+n.toFixed(0)) : n;
const Badge = ({ label, color, bg }) => <span style={{ fontSize:10, fontWeight:700, padding:'2px 8px', borderRadius:12, color, background:bg, whiteSpace:'nowrap' }}>{label}</span>;

export default function BillingView() {
  const [reports, setReports] = useState([]);
  const [active, setActive] = useState(null);
  const [tab, setTab] = useState('overview');
  const [uploading, setUploading] = useState(false);
  const [uploadProgress, setUploadProgress] = useState('');
  const [loading, setLoading] = useState(true);
  const [reportDate, setReportDate] = useState(new Date().toISOString().split('T')[0]);

  useEffect(() => { loadReports(); }, []);

  async function loadReports() {
    setLoading(true);
    const { data } = await getAllReports();
    setReports(data || []);
    if (data?.length > 0) { const r = await getReport(data[0].id); setActive(r.data); }
    setLoading(false);
  }

  async function handleFiles(files) {
    if (!files.length) return;
    setUploading(true);
    setUploadProgress('Parsing files…');
    try {
      const parsed = await parseAllFiles(Array.from(files));
      setUploadProgress('Saving to database…');
      const label = new Date(reportDate).toLocaleDateString('en-US', { month:'short', day:'numeric', year:'numeric' });
      const { data, error } = await saveUpload({ report_date: reportDate, label, filename: files[0].name, ...parsed });
      if (error) { alert('Save error: ' + error.message); }
      else { setUploadProgress('✅ Saved!'); await loadReports(); setTimeout(() => setUploadProgress(''), 2000); }
    } catch (e) { alert('Parse error: ' + e.message); }
    setUploading(false);
  }

  async function handleDelete(id) {
    if (!window.confirm('Delete this report?')) return;
    await deleteReport(id);
    await loadReports();
  }

  const kpis = active?.kpis || {};
  const TABS = [['overview','📊 Overview'],['outpatient','🏥 Outpatient'],['eligibility','✅ Eligibility'],['signoff','📋 Signoff'],['denied','❌ Denied'],['deductible','💳 Deductible'],['settled','✔ Settled'],['upload','📤 Upload'],['history','📅 History']];

  const KPI = ({ icon, label, value, color }) => (
    <div style={{ background:'#fff', borderRadius:10, padding:'14px 16px', boxShadow:'0 2px 8px rgba(0,0,0,0.05)', borderLeft:`4px solid ${color}` }}>
      <div style={{ fontSize:18, marginBottom:5 }}>{icon}</div>
      <div style={{ fontSize:20, fontWeight:800, color }}>{value}</div>
      <div style={{ fontSize:10, color:'#94A3B8', textTransform:'uppercase', letterSpacing:.8, marginTop:2, fontWeight:600 }}>{label}</div>
    </div>
  );

  if (loading) return <div style={{ padding:40, textAlign:'center', color:'#94A3B8' }}>Loading…</div>;

  return (
    <div style={{ background:'#F0F4F8', minHeight:'100vh', fontFamily:"'Segoe UI',Arial,sans-serif" }}>
      {/* Header */}
      <header style={{ background:'#fff', padding:'0 20px', borderBottom:'1px solid #E2E8F0', boxShadow:'0 1px 4px rgba(0,0,0,0.06)', display:'flex', alignItems:'center', height:58, gap:12 }}>
        <div style={{ fontSize:16, fontWeight:800, color:C.blue }}>InSynch <span style={{ color:C.green }}>HEALTH</span></div>
        <div style={{ width:1, height:20, background:'#E2E8F0' }}></div>
        <span style={{ fontSize:11, color:'#94A3B8' }}>Billing Operations</span>
        <div style={{ flex:1 }}></div>
        <select value={active?.id || ''} onChange={async e => { const r = await getReport(e.target.value); setActive(r.data); }}
          style={{ fontSize:12, border:'1.5px solid #E2E8F0', borderRadius:8, padding:'5px 10px', background:'#F8FAFC', fontFamily:'inherit', maxWidth:200 }}>
          {reports.map(r => <option key={r.id} value={r.id}>{r.label}</option>)}
        </select>
        <button onClick={() => signOut()} style={{ fontSize:11, padding:'5px 12px', border:'1px solid #E2E8F0', borderRadius:6, cursor:'pointer', background:'#fff', color:'#64748B' }}>Sign Out</button>
      </header>

      {/* Tab nav */}
      <div style={{ background:'#fff', display:'flex', borderBottom:'1px solid #E2E8F0', overflowX:'auto' }}>
        {TABS.map(([t,l]) => (
          <button key={t} onClick={() => setTab(t)}
            style={{ padding:'10px 16px', border:'none', borderBottom: tab===t ? `3px solid ${C.blue}` : '3px solid transparent',
              background:'transparent', color: tab===t ? C.blue : '#94A3B8', fontSize:12, fontWeight:600, cursor:'pointer', whiteSpace:'nowrap' }}>
            {l}
          </button>
        ))}
      </div>

      <div style={{ padding:'18px 20px' }}>

        {tab === 'overview' && (
          <div style={{ display:'flex', flexDirection:'column', gap:16 }}>
            <div style={{ display:'grid', gridTemplateColumns:'repeat(auto-fit,minmax(140px,1fr))', gap:12 }}>
              <KPI icon="📅" label="Appointments" value={kpis.appointments||0} color={C.blue}/>
              <KPI icon="💵" label="Copay Collected" value={fmt(kpis.copay_collected)} color={C.green}/>
              <KPI icon="📬" label="Submitted" value={kpis.claims_submitted||0} color={C.purple}/>
              <KPI icon="✅" label="Total Posted" value={fmt(kpis.total_posted)} color={C.teal}/>
              <KPI icon="⏳" label="Pending Deduct." value={kpis.pending_deductible||0} color={C.amber}/>
              <KPI icon="❌" label="Denied" value={kpis.denied_count||0} color={C.red}/>
            </div>

            {/* Outpatient + Signoff quick view */}
            <div style={{ display:'grid', gridTemplateColumns:'1fr 1fr', gap:14 }}>
              <div style={{ background:'#fff', borderRadius:10, padding:16, boxShadow:'0 2px 8px rgba(0,0,0,0.05)' }}>
                <div style={{ fontSize:13, fontWeight:700, marginBottom:12, color:C.navy }}>Today's Appointments</div>
                {(active?.outpatient||[]).slice(0,5).map((r,i) => (
                  <div key={i} style={{ display:'flex', justifyContent:'space-between', padding:'7px 0', borderBottom:'1px solid #F0F4F8', fontSize:12 }}>
                    <span style={{ fontWeight:600 }}>{r.patient?.split(',')[0] || r.patient}</span>
                    <span style={{ color: r.status==='Submitted'?C.green:C.amber, fontWeight:700 }}>{r.status==='Submitted'?'✓':'⏳'} ${r.collected||0}</span>
                  </div>
                ))}
              </div>
              <div style={{ background:'#fff', borderRadius:10, padding:16, boxShadow:'0 2px 8px rgba(0,0,0,0.05)' }}>
                <div style={{ fontSize:13, fontWeight:700, marginBottom:12, color:C.navy }}>Signoff Summary</div>
                {(active?.signoff||[]).map((r,i) => (
                  <div key={i} style={{ display:'flex', justifyContent:'space-between', padding:'7px 0', borderBottom:'1px solid #F0F4F8', fontSize:11 }}>
                    <span>{r.date}</span>
                    <span style={{ color:C.blue, fontWeight:700 }}>{r.submitted} sub</span>
                    <span style={{ color:C.green, fontWeight:700 }}>{r.posted_amt ? '$'+r.posted_amt.toLocaleString() : '—'}</span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        )}

        {tab === 'outpatient' && (
          <div style={{ background:'#fff', borderRadius:10, padding:16, boxShadow:'0 2px 8px rgba(0,0,0,0.05)' }}>
            <div style={{ fontSize:14, fontWeight:700, marginBottom:14, color:C.navy }}>🏥 Outpatient Appointments</div>
            <div style={{ overflowX:'auto' }}>
              <table style={{ width:'100%', borderCollapse:'collapse', fontSize:12 }}>
                <thead><tr style={{ background:'#F8FAFC' }}>
                  {['Time','Patient','ICD','CPT','Signed','Copay','Collected','Status','Notes'].map(h => (
                    <th key={h} style={{ padding:'9px 10px', textAlign:'left', fontSize:10, color:'#94A3B8', fontWeight:700, textTransform:'uppercase', borderBottom:'1px solid #E2E8F0', whiteSpace:'nowrap' }}>{h}</th>
                  ))}
                </tr></thead>
                <tbody>
                  {(active?.outpatient||[]).map((r,i) => (
                    <tr key={i} style={{ borderBottom:'1px solid #F0F4F8' }}>
                      <td style={{ padding:'9px 10px', fontSize:11, color:'#64748B', whiteSpace:'nowrap' }}>{r.time}</td>
                      <td style={{ padding:'9px 10px', fontWeight:600 }}>{r.patient}</td>
                      <td style={{ padding:'9px 10px', fontSize:10, color:'#64748B' }}>{r.icd}</td>
                      <td style={{ padding:'9px 10px' }}><Badge label={r.cpt} color={C.purple} bg='#F5F3FF'/></td>
                      <td style={{ padding:'9px 10px' }}><Badge label={r.signed||'—'} color={C.green} bg='#ECFDF5'/></td>
                      <td style={{ padding:'9px 10px', textAlign:'right' }}>${r.copay_due||0}</td>
                      <td style={{ padding:'9px 10px', textAlign:'right', color:C.green, fontWeight:700 }}>${r.collected||0}</td>
                      <td style={{ padding:'9px 10px' }}><Badge label={r.status||'—'} color={r.status==='Submitted'?C.green:C.amber} bg={r.status==='Submitted'?'#ECFDF5':'#FFFBEB'}/></td>
                      <td style={{ padding:'9px 10px', fontSize:10.5, color:'#64748B', maxWidth:160 }}>{r.notes}</td>
                    </tr>
                  ))}
                </tbody>
                <tfoot><tr style={{ background:'#F0F4F8' }}>
                  <td colSpan={6} style={{ padding:'9px 10px', fontWeight:700 }}>TOTAL</td>
                  <td style={{ padding:'9px 10px', color:C.green, fontWeight:800 }}>${(active?.outpatient||[]).reduce((s,r)=>s+(r.collected||0),0)}</td>
                  <td colSpan={2}></td>
                </tr></tfoot>
              </table>
            </div>
          </div>
        )}

        {tab === 'eligibility' && (
          <div style={{ background:'#fff', borderRadius:10, padding:16, boxShadow:'0 2px 8px rgba(0,0,0,0.05)' }}>
            <div style={{ fontSize:14, fontWeight:700, marginBottom:14, color:C.navy }}>✅ Eligibility Verification</div>
            <div style={{ overflowX:'auto' }}>
              <table style={{ width:'100%', borderCollapse:'collapse', fontSize:12 }}>
                <thead><tr style={{ background:'#F8FAFC' }}>
                  {['Time','Patient','Insurance','Network','Copay','Deductible','Ded.Met','Due','CPT','Notes'].map(h => (
                    <th key={h} style={{ padding:'9px 10px', textAlign:'left', fontSize:10, color:'#94A3B8', fontWeight:700, textTransform:'uppercase', borderBottom:'1px solid #E2E8F0', whiteSpace:'nowrap' }}>{h}</th>
                  ))}
                </tr></thead>
                <tbody>
                  {(active?.eligibility||[]).map((r,i) => (
                    <tr key={i} style={{ borderBottom:'1px solid #F0F4F8' }}>
                      <td style={{ padding:'9px 10px', fontSize:11, color:'#64748B', whiteSpace:'nowrap' }}>{r.time}</td>
                      <td style={{ padding:'9px 10px', fontWeight:600 }}>{r.patient}</td>
                      <td style={{ padding:'9px 10px', fontSize:11.5 }}>{r.insurance}</td>
                      <td style={{ padding:'9px 10px' }}><Badge label={r.network||'—'} color={r.network==='INN'?C.green:'#64748B'} bg={r.network==='INN'?'#ECFDF5':'#F8FAFC'}/></td>
                      <td style={{ padding:'9px 10px', textAlign:'right' }}>${r.copay||0}</td>
                      <td style={{ padding:'9px 10px', textAlign:'right' }}>${r.deductible||0}</td>
                      <td style={{ padding:'9px 10px', textAlign:'right', color:C.green }}>${r.ded_met||0}</td>
                      <td style={{ padding:'9px 10px', textAlign:'right', color:C.green, fontWeight:700 }}>${r.due||0}</td>
                      <td style={{ padding:'9px 10px' }}><Badge label={r.cpt||'—'} color={C.purple} bg='#F5F3FF'/></td>
                      <td style={{ padding:'9px 10px', fontSize:10.5, color:'#64748B', maxWidth:160 }}>{(r.notes||'').substring(0,60)}</td>
                    </tr>
                  ))}
                </tbody>
                <tfoot><tr style={{ background:'#F0F4F8' }}>
                  <td colSpan={7} style={{ padding:'9px 10px', fontWeight:700 }}>TOTAL DUE</td>
                  <td style={{ padding:'9px 10px', color:C.green, fontWeight:800 }}>${(active?.eligibility||[]).reduce((s,r)=>s+(r.due||0),0)}</td>
                  <td colSpan={2}></td>
                </tr></tfoot>
              </table>
            </div>
          </div>
        )}

        {tab === 'signoff' && (
          <div style={{ background:'#fff', borderRadius:10, padding:16, boxShadow:'0 2px 8px rgba(0,0,0,0.05)' }}>
            <div style={{ fontSize:14, fontWeight:700, marginBottom:14, color:C.navy }}>📋 Working Signoff Log</div>
            <div style={{ overflowX:'auto' }}>
              <table style={{ width:'100%', borderCollapse:'collapse', fontSize:12 }}>
                <thead><tr style={{ background:'#F8FAFC' }}>
                  {['Date','Drafted','Range','Submitted','AR Cases','AR Amount','Posted #','Posted $','Denials'].map(h => (
                    <th key={h} style={{ padding:'9px 10px', textAlign:'left', fontSize:10, color:'#94A3B8', fontWeight:700, textTransform:'uppercase', borderBottom:'1px solid #E2E8F0' }}>{h}</th>
                  ))}
                </tr></thead>
                <tbody>
                  {(active?.signoff||[]).map((r,i) => (
                    <tr key={i} style={{ borderBottom:'1px solid #F0F4F8' }}>
                      <td style={{ padding:'9px 10px', fontWeight:600 }}>{r.date}</td>
                      <td style={{ padding:'9px 10px', color:'#64748B' }}>{r.drafted||'—'}</td>
                      <td style={{ padding:'9px 10px', fontSize:11, color:'#64748B' }}>{r.date_range||'—'}</td>
                      <td style={{ padding:'9px 10px', color:C.blue, fontWeight:700 }}>{r.submitted||'—'}</td>
                      <td style={{ padding:'9px 10px' }}>{r.ar_cases||'—'}</td>
                      <td style={{ padding:'9px 10px', color:C.purple, fontWeight:600 }}>{r.ar_amount?'$'+r.ar_amount.toLocaleString():'—'}</td>
                      <td style={{ padding:'9px 10px', color:'#64748B' }}>{r.posted_n||'—'}</td>
                      <td style={{ padding:'9px 10px', color:C.green, fontWeight:700 }}>{r.posted_amt?'$'+r.posted_amt.toLocaleString():'—'}</td>
                      <td style={{ padding:'9px 10px', color:r.denials>0?C.red:'#64748B', fontWeight:r.denials>0?700:400 }}>{r.denials||'—'}</td>
                    </tr>
                  ))}
                </tbody>
                <tfoot><tr style={{ background:C.navy }}>
                  {['TOTALS','','','','','','',...['','']].map((v,i) => <td key={i} style={{ padding:'9px 10px', color:'#fff', fontWeight:700 }}>{v}</td>)}
                </tr></tfoot>
              </table>
            </div>
          </div>
        )}

        {tab === 'denied' && (
          <div style={{ background:'#fff', borderRadius:10, padding:16, boxShadow:'0 2px 8px rgba(0,0,0,0.05)' }}>
            <div style={{ fontSize:14, fontWeight:700, marginBottom:14, color:C.navy }}>❌ Denied Claims</div>
            {(active?.denied||[]).length === 0
              ? <div style={{ padding:'30px 0', textAlign:'center', color:C.green, fontSize:13, fontWeight:600 }}>✓ No denied claims for this report</div>
              : <div style={{ overflowX:'auto' }}>
                  <table style={{ width:'100%', borderCollapse:'collapse', fontSize:12 }}>
                    <thead><tr style={{ background:'#F8FAFC' }}>
                      {['Patient','Insurance','DOS','CPT','Charges','Action','Comment'].map(h => (
                        <th key={h} style={{ padding:'9px 10px', textAlign:'left', fontSize:10, color:'#94A3B8', fontWeight:700, textTransform:'uppercase', borderBottom:'1px solid #E2E8F0' }}>{h}</th>
                      ))}
                    </tr></thead>
                    <tbody>
                      {(active?.denied||[]).map((r,i) => (
                        <tr key={i} style={{ borderBottom:'1px solid #F0F4F8' }}>
                          <td style={{ padding:'9px 10px', fontWeight:600 }}>{r.patient}</td>
                          <td style={{ padding:'9px 10px' }}>{r.insurance}</td>
                          <td style={{ padding:'9px 10px', fontSize:11 }}>{r.dos}</td>
                          <td style={{ padding:'9px 10px' }}><Badge label={r.cpt} color={C.purple} bg='#F5F3FF'/></td>
                          <td style={{ padding:'9px 10px', color:C.red, fontWeight:700 }}>${r.charges}</td>
                          <td style={{ padding:'9px 10px' }}><Badge label={r.action} color={C.red} bg='#FEF2F2'/></td>
                          <td style={{ padding:'9px 10px', fontSize:11, color:'#64748B', maxWidth:250 }}>{r.comment}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
            }
          </div>
        )}

        {tab === 'deductible' && (
          <div style={{ background:'#fff', borderRadius:10, padding:16, boxShadow:'0 2px 8px rgba(0,0,0,0.05)' }}>
            <div style={{ fontSize:14, fontWeight:700, marginBottom:14, color:C.navy }}>💳 Pending Deductibles</div>
            <div style={{ overflowX:'auto' }}>
              <table style={{ width:'100%', borderCollapse:'collapse', fontSize:12 }}>
                <thead><tr style={{ background:'#F8FAFC' }}>
                  {['Patient','Admit','Insurance','Class','Filing','Deductible Remaining','Status','CPT','Provider'].map(h => (
                    <th key={h} style={{ padding:'9px 10px', textAlign:'left', fontSize:10, color:'#94A3B8', fontWeight:700, textTransform:'uppercase', borderBottom:'1px solid #E2E8F0' }}>{h}</th>
                  ))}
                </tr></thead>
                <tbody>
                  {(active?.deductible||[]).map((r,i) => (
                    <tr key={i} style={{ borderBottom:'1px solid #F0F4F8' }}>
                      <td style={{ padding:'9px 10px', fontWeight:600 }}>{r.name}</td>
                      <td style={{ padding:'9px 10px', fontSize:11 }}>{r.admit_date}</td>
                      <td style={{ padding:'9px 10px' }}>{r.insurance}</td>
                      <td style={{ padding:'9px 10px', fontSize:11, color:'#64748B' }}>{r.class}</td>
                      <td style={{ padding:'9px 10px', fontSize:11 }}>{r.filing_limit}</td>
                      <td style={{ padding:'9px 10px', color:C.amber, fontWeight:700 }}>{r.inn_ded}</td>
                      <td style={{ padding:'9px 10px' }}><Badge label={r.status?.includes('Pending')?'Pending':'Done'} color={C.amber} bg='#FFFBEB'/></td>
                      <td style={{ padding:'9px 10px' }}><Badge label={r.cpt} color={C.purple} bg='#F5F3FF'/></td>
                      <td style={{ padding:'9px 10px', fontSize:11.5 }}>{r.provider}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {tab === 'settled' && (
          <div style={{ background:'#fff', borderRadius:10, padding:16, boxShadow:'0 2px 8px rgba(0,0,0,0.05)' }}>
            <div style={{ fontSize:14, fontWeight:700, marginBottom:14, color:C.navy }}>✔ Settled Claims</div>
            <div style={{ overflowX:'auto' }}>
              <table style={{ width:'100%', borderCollapse:'collapse', fontSize:12 }}>
                <thead><tr style={{ background:'#F8FAFC' }}>
                  {['#','Patient','Date of Service','Working Date','Status','Notes'].map(h => (
                    <th key={h} style={{ padding:'9px 10px', textAlign:'left', fontSize:10, color:'#94A3B8', fontWeight:700, textTransform:'uppercase', borderBottom:'1px solid #E2E8F0' }}>{h}</th>
                  ))}
                </tr></thead>
                <tbody>
                  {(active?.settled||[]).map((r,i) => (
                    <tr key={i} style={{ borderBottom:'1px solid #F0F4F8' }}>
                      <td style={{ padding:'9px 10px', color:'#94A3B8', fontSize:11 }}>{i+1}</td>
                      <td style={{ padding:'9px 10px', fontWeight:600 }}>{r.patient}</td>
                      <td style={{ padding:'9px 10px', fontSize:11 }}>{r.dos}</td>
                      <td style={{ padding:'9px 10px', fontSize:11, color:'#64748B' }}>{r.working_date}</td>
                      <td style={{ padding:'9px 10px' }}><Badge label="✓ Settled" color={C.green} bg='#ECFDF5'/></td>
                      <td style={{ padding:'9px 10px', fontSize:11, color:'#64748B' }}>{r.notes}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {tab === 'upload' && (
          <div style={{ display:'flex', flexDirection:'column', gap:16 }}>
            <div style={{ background:'#fff', borderRadius:12, padding:20, boxShadow:'0 2px 8px rgba(0,0,0,0.05)' }}>
              <div style={{ fontSize:14, fontWeight:700, marginBottom:16, color:C.navy }}>📤 Upload Daily Files</div>
              <div style={{ marginBottom:14 }}>
                <label style={{ fontSize:11, fontWeight:700, color:'#64748B', display:'block', marginBottom:6 }}>REPORT DATE</label>
                <input type="date" value={reportDate} onChange={e=>setReportDate(e.target.value)}
                  style={{ width:'100%', padding:'10px 12px', border:'1.5px solid #E2E8F0', borderRadius:8, fontSize:13, fontFamily:'inherit' }}/>
              </div>
              <label style={{ display:'block', border:'2px dashed #CBD5E1', borderRadius:12, padding:'36px 20px', textAlign:'center', cursor:'pointer', background:'#F8FAFC', transition:'all .2s' }}
                onDragOver={e=>{e.preventDefault();e.currentTarget.style.borderColor=C.blue;e.currentTarget.style.background='#EFF6FF'}}
                onDragLeave={e=>{e.currentTarget.style.borderColor='#CBD5E1';e.currentTarget.style.background='#F8FAFC'}}
                onDrop={e=>{e.preventDefault();e.currentTarget.style.borderColor='#CBD5E1';e.currentTarget.style.background='#F8FAFC';handleFiles(e.dataTransfer.files);}}>
                <input type="file" multiple accept=".xlsx,.xls" onChange={e=>handleFiles(e.target.files)} style={{ display:'none' }}/>
                <div style={{ fontSize:40, marginBottom:12 }}>📁</div>
                <div style={{ fontSize:16, fontWeight:700, color:'#0F172A', marginBottom:6 }}>Drop all 6 files here</div>
                <div style={{ fontSize:12, color:'#94A3B8', marginBottom:16 }}>Or click to browse · Files auto-detected by name</div>
                <div style={{ display:'flex', gap:8, flexWrap:'wrap', justifyContent:'center' }}>
                  {[['✔ Settled',C.green],['🏥 Outpatient',C.blue],['📋 Signoff',C.purple],['💳 Deductible',C.amber],['✅ Eligibility',C.teal],['❌ Denied',C.red]].map(([l,c]) => (
                    <span key={l} style={{ padding:'5px 12px', border:`1.5px solid ${c}`, color:c, borderRadius:8, fontSize:11.5, fontWeight:600 }}>{l}</span>
                  ))}
                </div>
              </label>
              {uploading && (
                <div style={{ marginTop:14, padding:'12px 16px', background:'#EFF6FF', borderRadius:8, border:'1px solid #DBEAFE', fontSize:13, color:C.blue, fontWeight:600 }}>
                  ⏳ {uploadProgress}
                </div>
              )}
              {!uploading && uploadProgress && (
                <div style={{ marginTop:14, padding:'12px 16px', background:'#ECFDF5', borderRadius:8, border:'1px solid #A7F3D0', fontSize:13, color:C.green, fontWeight:600 }}>
                  {uploadProgress}
                </div>
              )}
            </div>
          </div>
        )}

        {tab === 'history' && (
          <div style={{ display:'flex', flexDirection:'column', gap:12 }}>
            <div style={{ fontSize:14, fontWeight:700, color:C.navy }}>📅 Upload History — {reports.length} Reports</div>
            {reports.map((r, i) => (
              <div key={r.id} style={{ background:'#fff', borderRadius:10, padding:'14px 16px', boxShadow:'0 2px 8px rgba(0,0,0,0.05)', display:'flex', alignItems:'center', gap:12, border: i===0?`1.5px solid ${C.blue}`:'1px solid #E2E8F0' }}>
                <div style={{ flex:1, minWidth:0 }}>
                  <div style={{ fontSize:13, fontWeight:700, color:'#0F172A' }}>{r.label}</div>
                  <div style={{ fontSize:11, color:'#94A3B8', marginTop:2 }}>{r.report_date} · {r.filename}</div>
                  <div style={{ display:'flex', gap:12, marginTop:6, flexWrap:'wrap' }}>
                    <span style={{ fontSize:11, color:C.blue, fontWeight:600 }}>📅 {r.kpis?.appointments||0} appts</span>
                    <span style={{ fontSize:11, color:C.green, fontWeight:600 }}>💵 ${r.kpis?.copay_collected||0}</span>
                    <span style={{ fontSize:11, color:C.teal, fontWeight:600 }}>✅ ${r.kpis?.total_posted||0}</span>
                    <span style={{ fontSize:11, color:r.kpis?.denied_count>0?C.red:'#94A3B8', fontWeight:600 }}>❌ {r.kpis?.denied_count||0}</span>
                  </div>
                </div>
                <div style={{ display:'flex', gap:6, flexShrink:0 }}>
                  {i===0 && <span style={{ background:C.blue, color:'#fff', fontSize:10, fontWeight:700, padding:'3px 9px', borderRadius:10 }}>Active</span>}
                  <button onClick={() => getReport(r.id).then(res=>setActive(res.data))}
                    style={{ fontSize:11, padding:'5px 11px', border:`1.5px solid ${C.blue}`, color:C.blue, borderRadius:6, cursor:'pointer', background:'#fff', fontFamily:'inherit' }}>Load</button>
                  {r.filename !== 'seed' && (
                    <button onClick={() => handleDelete(r.id)}
                      style={{ fontSize:11, padding:'5px 11px', border:'1.5px solid #FECACA', color:C.red, borderRadius:6, cursor:'pointer', background:'#fff', fontFamily:'inherit' }}>Del</button>
                  )}
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
