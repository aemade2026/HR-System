const { describe, it, after } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { JSDOM } = require('jsdom');

describe('Request approval Supabase persistence', () => {
  const doms = [];
  const companyId = '11111111-2222-3333-4444-555555555555';
  const requestId = '22222222-3333-4444-8888-666666666666';
  const employeeId = 'aa69f711-7ca3-41dc-b628-42a5dda853f6';

  function createEnvironment(updatedRow) {
    let updatePayload = null;
    const requestQuery = {
      update(payload) {
        updatePayload = payload;
        return requestQuery;
      },
      select() {
        return requestQuery;
      },
      eq() {
        return requestQuery;
      },
      maybeSingle: async () => ({ data: updatedRow, error: null })
    };
    const mockSupabase = {
      auth: {
        getSession: async () => ({ data: { session: { user: { id: 'auth-user' } } }, error: null })
      },
      from(table) {
        if (table === 'requests') return requestQuery;
        return {
          insert: async rows => ({ data: rows, error: null })
        };
      }
    };

    const html = fs.readFileSync(path.resolve(__dirname, '../index.html'), 'utf8');
    const dom = new JSDOM(html, { url: 'http://localhost/', runScripts: 'outside-only' });
    doms.push(dom);
    const { window } = dom;
    window.supabase = { createClient: () => mockSupabase };
    window.localStorage.setItem('JISR_AUTH_SESSION', JSON.stringify({
      employeeId,
      name: 'أحمد عماد',
      role: 'programmer',
      company_id: companyId
    }));
    window.localStorage.setItem('JISR_COMPANY_ID', companyId);
    window.eval(fs.readFileSync(path.resolve(__dirname, '../api.js'), 'utf8'));
    window.ApiService.simulateDelay = () => Promise.resolve();

    const db = window.LocalDatabase.getDB();
    db.requests = [{
      id: requestId,
      company_id: companyId,
      employeeId,
      type: 'annual_leave',
      status: 'pending',
      reason: 'إجازة',
      daysCount: 1
    }];
    window.LocalDatabase.saveDB(db);
    return { window, getUpdatePayload: () => updatePayload };
  }

  after(() => {
    doms.forEach(dom => dom.window.close());
  });

  it('does not report success when Supabase updates zero rows', async () => {
    const { window, getUpdatePayload } = createEnvironment(null);

    const result = await window.ApiService.approveRequest(requestId);
    const db = window.LocalDatabase.getDB();

    assert.strictEqual(result.success, false);
    assert.strictEqual(result.pendingSync, true);
    assert.strictEqual(getUpdatePayload().status, 'approved');
    assert.strictEqual(db.requests[0].status, 'approved');
    assert.strictEqual(db.requests[0].pendingSync, true);
    assert.ok(db.syncQueue.some(item => item.table === 'requests' && item.id === requestId));
  });

  it('reports success when Supabase returns the updated request row', async () => {
    const { window } = createEnvironment({ id: requestId });

    const result = await window.ApiService.approveRequest(requestId);

    assert.strictEqual(result.success, true);
    assert.strictEqual(result.data.status, 'approved');
  });
});
