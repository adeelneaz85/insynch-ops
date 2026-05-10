import * as XLSX from 'xlsx';

export function detectFileType(filename) {
  const f = filename.toLowerCase();
  if (f.includes('settled')) return 'settled';
  if (f.includes('out_patient') || f.includes('outpatient')) return 'outpatient';
  if (f.includes('signoff') || f.includes('working')) return 'signoff';
  if (f.includes('deductible') || f.includes('voyages') || f.includes('mbhc')) return 'deductible';
  if (f.includes('eligib')) return 'eligibility';
  if (f.includes('denied')) return 'denied';
  return null;
}

export function parseWorkbook(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = (e) => {
      try {
        const wb = XLSX.read(e.target.result, { type: 'binary' });
        const sheets = {};
        wb.SheetNames.forEach(name => {
          sheets[name] = XLSX.utils.sheet_to_json(wb.Sheets[name], { defval: '' });
        });
        resolve(sheets);
      } catch (err) { reject(err); }
    };
    reader.onerror = reject;
    reader.readAsBinaryString(file);
  });
}

export async function parseAllFiles(files) {
  const result = { outpatient: [], signoff: [], denied: [], deductible: [], eligibility: [], settled: [] };
  
  for (const file of files) {
    const type = detectFileType(file.name);
    if (!type) continue;
    const sheets = await parseWorkbook(file);
    const rows = Object.values(sheets)[0] || [];

    if (type === 'outpatient') {
      result.outpatient = rows.filter(r => r['Patient'] || r['Name']).map(r => ({
        time: r['Time'] || r['Appt Time'] || '',
        patient: r['Patient'] || r['Name'] || '',
        icd: r['ICD'] || '',
        cpt: r['CPT'] || '',
        signed: r['Provider Sign'] || '',
        copay_due: parseFloat(r['Total Copay']) || 0,
        collected: parseFloat(r['Copay Collected']) || 0,
        status: r['Status'] || '',
        notes: r['Comments'] || '',
        expected: parseFloat(r['Expected Collected']) || 0,
      }));
    }

    if (type === 'signoff') {
      result.signoff = rows.filter(r => r['WORKING DATE'] || r['No. Of Claims Submitted']).map(r => ({
        date: r['WORKING DATE'] || '',
        drafted: parseFloat(r['No. Of Claims Drafted (Charge created)']) || 0,
        date_range: r['Date Range'] || '',
        submitted: parseFloat(r['No. Of Claims Submitted']) || 0,
        ar_cases: parseFloat(r['Followup done on AR cases.  (No. of Claims)']) || 0,
        ar_amount: parseFloat(r['Amount of Followup claims']) || 0,
        posted_n: parseFloat(r['No. of Posted Claims']) || 0,
        posted_amt: parseFloat(r['Amount Posted']) || 0,
        denials: parseFloat(r['No. of Denials Received & FU']) || 0,
      }));
    }

    if (type === 'denied') {
      result.denied = rows.filter(r => r['Patient Name']).map(r => ({
        patient: r['Patient Name'] || '',
        insurance: r['Insurance Company'] || '',
        dos: r['DOS'] || '',
        cpt: r['Code'] || '',
        charges: parseFloat(r['Total Charges']) || 0,
        action: r['Action'] || '',
        comment: r['Comment'] || '',
      }));
    }

    if (type === 'deductible') {
      result.deductible = rows.filter(r => r['Name'] && !String(r['Name']).includes('NOTICE') && r['Name'] !== 'Name').map(r => ({
        name: r['Name'] || '',
        admit_date: r['Admit Date'] || '',
        insurance: r['Insurance'] || '',
        class: r['Insurance Financial Class'] || '',
        filing_limit: r['Timely Filing Limit'] || '',
        inn_ded: r['IN NETWORK Deductible Status'] || '',
        status: r['Billing Status'] || '',
        cpt: r['Cpt'] || '',
        provider: r['AttendingProvider'] || '',
        check_date: r['Last Check Date'] || '',
      }));
    }

    if (type === 'eligibility') {
      const sheetValues = Object.values(sheets);
      result.eligibility = (sheetValues[0] || []).filter(r => r['Patient name']).map(r => ({
        patient: r['Patient name'] || '',
        time: r['Appt Time'] || '',
        insurance: r['Primary Insurance'] || '',
        network: r['INN/OON'] || '',
        copay: parseFloat(r['Copay']) || 0,
        deductible: parseFloat(r['Deductible']) || 0,
        ded_met: parseFloat(r['Ded.Met']) || 0,
        due: parseFloat(r['Due for Current Visit']) || 0,
        cpt: r['CPT'] || '',
        notes: r['Notes'] || '',
      }));
    }

    if (type === 'settled') {
      result.settled = rows.map(r => ({
        patient: r['Name'] || '',
        dos: r['DOS'] || '',
        working_date: r['Working Date'] || '',
        status: r['Status'] || 'Settled',
        notes: r['Comments'] || '',
      })).filter(r => r.patient);
    }
  }

  // Compute KPIs
  const totalCollected = result.outpatient.reduce((s, r) => s + (r.collected || 0), 0);
  const totalSubmitted = result.signoff.reduce((s, r) => s + (r.submitted || 0), 0);
  const totalPosted = result.signoff.reduce((s, r) => s + (r.posted_amt || 0), 0);
  const totalARAmount = result.signoff.reduce((s, r) => s + (r.ar_amount || 0), 0);
  const pendingDed = result.deductible.filter(r => String(r.status).includes('Pending')).length;
  const eligTotal = result.eligibility.reduce((s, r) => s + (r.due || 0), 0);

  result.kpis = {
    appointments: result.outpatient.length,
    copay_collected: totalCollected,
    claims_submitted: totalSubmitted,
    total_posted: totalPosted,
    ar_amount: totalARAmount,
    pending_deductible: pendingDed,
    denied_count: result.denied.length,
    settled_count: result.settled.length,
    eligibility_due: eligTotal,
  };

  return result;
}
