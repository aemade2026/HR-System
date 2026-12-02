const { describe, it, after } = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

describe('AE HR-SYSTEM Supabase Config & Audit Logs Sync Tests', () => {
  const allDoms = [];

  function createEnv({ mockSupabase = null, hasSession = true } = {}) {
    const htmlPath = path.resolve(__dirname, '../index.html');
    const apiPath = path.resolve(__dirname, '../api.js');
    const html = fs.readFileSync(htmlPath, 'utf8');

    const dom = new JSDOM(html, {
      url: 'http://localhost/',
      runScripts: 'outside-only',
      pretendToBeVisual: true
    });
    allDoms.push(dom);

    const { window } = dom;
    window.scrollTo = () => {};
    window.alert = () => {};
    window.confirm = () => true;

    if (mockSupabase) {
      window.supabase = { createClient: () => mockSupabase };
    }

    if (hasSession) {
      window.localStorage.setItem('JISR_AUTH_SESSION', JSON.stringify({
        employeeId: 'aa69f711-7ca3-41dc-b628-42a5dda853f6',
        name: 'أحمد عماد',
        role: 'programmer',
        company_id: '11111111-2222-3333-4444-555555555555'
      }));
      window.localStorage.setItem('JISR_COMPANY_ID', '11111111-2222-3333-4444-555555555555');
    }

    window.eval(fs.readFileSync(apiPath, 'utf8'));
    if (window.ApiService) {
      window.ApiService.simulateDelay = () => Promise.resolve();
    }
    return { window, dom };
  }

  after(() => {
    allDoms.forEach((dom) => {
      try { dom.window.close(); } catch {}
    });
  });

  it('1. static supabase-config.js exists and preserves pre-initialized window.__SUPABASE_CONFIG__', () => {
    const configPath = path.resolve(__dirname, '../supabase-config.js');
    assert.strictEqual(fs.existsSync(configPath), true, 'supabase-config.js must exist for static hosting');

    const dom = new JSDOM('<!doctype html><html><body></body></html>', {
      url: 'https://hrsystem-seven.vercel.app/',
      runScripts: 'outside-only'
    });
    allDoms.push(dom);

    dom.window.__SUPABASE_CONFIG__ = { url: 'https://example.supabase.co', anonKey: 'test-key' };
    dom.window.eval(fs.readFileSync(configPath, 'utf8'));
    assert.deepStrictEqual(
      dom.window.__SUPABASE_CONFIG__,
      { url: 'https://example.supabase.co', anonKey: 'test-key' }
    );
  });

  it('2. AuditMiddleware.log sends performed_by as JSON object and omits target_id', async () => {
    const inserted = [];
    const mockSupabase = {
      auth: {
        getSession: async () => ({ data: { session: { user: { id: 'u-1' } } }, error: null })
      },
      from: (table) => ({
        insert: async (rows) => {
          inserted.push({ table, rows });
          return { data: rows, error: null };
        }
      })
    };

    const { window } = createEnv({ mockSupabase });
    window.AuditMiddleware.log({
      action: 'APPROVE_REQUEST',
      actionType: 'اعتماد',
      target: 'requests',
      targetId: '22222222-3333-4444-8888-666666666666',
      details: 'اعتماد طلب إجازة',
      payload: { company_id: '11111111-2222-3333-4444-555555555555' }
    });
    await window.AuditMiddleware.waitForSync(500);

    assert.strictEqual(inserted.length, 1);
    assert.strictEqual(inserted[0].table, 'audit_logs');
    const row = inserted[0].rows[0];
    assert.strictEqual('target_id' in row, false, 'target_id must not be sent to avoid PGRST204');
    assert.strictEqual(typeof row.performed_by, 'object');
    assert.strictEqual(row.performed_by.id, 'aa69f711-7ca3-41dc-b628-42a5dda853f6');
    assert.strictEqual(row.performed_by.name, 'أحمد عماد');
    assert.strictEqual(row.performed_by.role, 'programmer');
  });

  it('3. AuditMiddleware.log skips Supabase insert when auth session is missing or company_id is not a UUID', async () => {
    let insertCount = 0;
    const mockSupabase = {
      auth: {
        getSession: async () => ({ data: { session: null }, error: null })
      },
      from: () => ({
        insert: async () => {
          insertCount++;
          return { data: [], error: null };
        }
      })
    };

    const { window } = createEnv({ mockSupabase, hasSession: false });
    window.AuditMiddleware.log({
      action: 'REGISTER_NEW_EMPLOYEE',
      actionType: 'إضافة',
      target: 'employees',
      targetId: 'EMP-0001',
      details: 'تسجيل مرشح جديد',
      payload: { company_id: '11111111-2222-3333-4444-555555555555' }
    });
    await window.AuditMiddleware.waitForSync(500);

    window.AuditMiddleware.log({
      action: 'LOGIN',
      target: 'auth',
      details: 'invalid comp',
      payload: { company_id: 'COMP-INVALID' }
    });
    await window.AuditMiddleware.waitForSync(500);

    assert.strictEqual(insertCount, 0);
  });

  it('4. AuditMiddleware.log recovers from PGRST204 missing column or 22P02 uuid performed_by and caches capability', async () => {
    const attempts = [];
    const mockSupabase = {
      auth: {
        getSession: async () => ({ data: { session: { user: { id: 'u-1' } } }, error: null })
      },
      from: () => ({
        insert: async (rows) => {
          attempts.push(rows[0]);
          if ('details' in rows[0]) {
            return {
              data: null,
              error: { code: 'PGRST204', message: "Could not find the 'details' column of 'audit_logs' in the schema cache" }
            };
          }
          if (rows[0].performed_by && typeof rows[0].performed_by === 'object') {
            return {
              data: null,
              error: { code: '22P02', message: 'invalid input syntax for type uuid: "{...}"' }
            };
          }
          return { data: rows, error: null };
        }
      })
    };

    const { window } = createEnv({ mockSupabase });
    // First call adapts both PGRST204 (details) and 22P02 (performed_by uuid) and persists schema caps
    window.AuditMiddleware.log({
      action: 'UPDATE_SETTINGS',
      target: 'settings',
      details: 'تحديث',
      payload: { company_id: '11111111-2222-3333-4444-555555555555' }
    });
    await window.AuditMiddleware.waitForSync(500);
    assert.strictEqual(attempts.length, 3);

    // Second call succeeds on the first try using cached capabilities
    const beforeSecond = attempts.length;
    window.AuditMiddleware.log({
      action: 'UPDATE_SETTINGS',
      target: 'settings',
      details: 'تحديث 2',
      payload: { company_id: '11111111-2222-3333-4444-555555555555' }
    });
    await window.AuditMiddleware.waitForSync(500);

    assert.strictEqual(attempts.length - beforeSecond, 1, 'Second call should succeed in 1 attempt using cached capabilities');
    const lastRow = attempts[attempts.length - 1];
    assert.strictEqual('details' in lastRow, false);
    assert.strictEqual(lastRow.performed_by, 'aa69f711-7ca3-41dc-b628-42a5dda853f6');
  });

  it('5. ApiService.logout records LOGOUT audit log before signOut', async () => {
    const events = [];
    const mockSupabase = {
      auth: {
        getSession: async () => ({ data: { session: { user: { id: 'u-1' } } }, error: null }),
        signOut: async () => {
          events.push('signOut');
          return { error: null };
        }
      },
      from: () => ({
        insert: async (rows) => {
          events.push(`insert:${rows[0].action}`);
          return { data: rows, error: null };
        }
      })
    };

    const { window } = createEnv({ mockSupabase });
    const res = await window.ApiService.logout();
    assert.strictEqual(res.success, true);
    assert.deepStrictEqual(events, ['insert:LOGOUT', 'signOut']);
  });

  it('6. ApiService.getAuditLogs normalizes JSONB object, JSON string, and plain string performed_by', async () => {
    const mockRows = [
      {
        id: '1',
        company_id: '11111111-2222-3333-4444-555555555555',
        action: 'APPROVE_REQUEST',
        target: 'requests',
        details: 'اعتماد إجازة',
        performed_by: { id: 'emp-1', name: 'سارة محمد', role: 'manager', roleArabic: 'مدير' },
        created_at: '2026-12-02T10:00:00.000Z'
      },
      {
        id: '2',
        company_id: '11111111-2222-3333-4444-555555555555',
        action: 'LOGIN',
        target: 'auth',
        details: 'تسجيل دخول',
        performed_by: JSON.stringify({ id: 'emp-2', name: 'علي حسن', role: 'employee', roleArabic: 'موظف' }),
        created_at: '2026-12-02T09:00:00.000Z'
      },
      {
        id: '3',
        company_id: '11111111-2222-3333-4444-555555555555',
        action: 'CREATE_EMPLOYEE',
        target: 'employees',
        details: 'إضافة موظف',
        performed_by: 'أحمد عماد',
        created_at: '2026-12-02T08:00:00.000Z'
      }
    ];

    const mockSupabase = {
      from: () => {
        const q = {
          select: () => q,
          eq: () => q,
          order: () => q,
          limit: async () => ({ data: mockRows, error: null })
        };
        return q;
      }
    };

    const { window } = createEnv({ mockSupabase });
    const res = await window.ApiService.getAuditLogs();
    assert.strictEqual(res.success, true);
    assert.strictEqual(res.data.length, 3);
    assert.strictEqual(res.data[0].performedBy.name, 'سارة محمد');
    assert.strictEqual(res.data[0].actionType, 'اعتماد');
    assert.strictEqual(res.data[1].performedBy.name, 'علي حسن');
    assert.strictEqual(res.data[1].actionType, 'تسجيل');
    assert.strictEqual(res.data[2].performedBy.name, 'أحمد عماد');
    assert.strictEqual(res.data[2].actionType, 'إضافة');
  });
});
