'use client';

import { useEffect, useMemo, useState } from 'react';
import { createClient, SupabaseClient } from '@supabase/supabase-js';

type Customer = { id: string; name: string; phone: string };
type Product = { id: string; name: string; price_paise: number; stock_qty: number; unit: string };
type Sale = { id: string; customer_id: string; total_paise: number; is_void?: boolean };
type Payment = { id: string; customer_id: string; amount_paise: number };

export default function AdminPage() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL || '';
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY || '';

  const [supabase, setSupabase] = useState<SupabaseClient | null>(null);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loggedIn, setLoggedIn] = useState(false);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  const [customers, setCustomers] = useState<Customer[]>([]);
  const [products, setProducts] = useState<Product[]>([]);
  const [sales, setSales] = useState<Sale[]>([]);
  const [payments, setPayments] = useState<Payment[]>([]);

  useEffect(() => {
    if (url && anon) {
      const client = createClient(url, anon);
      setSupabase(client);
      client.auth.getSession().then(({ data }) => {
        if (data.session) {
          setLoggedIn(true);
          loadData(client);
        }
      });
    }
  }, [url, anon]);

  async function loadData(client: SupabaseClient) {
    setLoading(true);
    setError('');
    try {
      const [c, p, s, pay] = await Promise.all([
        client.from('customers').select('id,name,phone').is('deleted_at', null),
        client.from('products').select('id,name,price_paise,stock_qty,unit').is('deleted_at', null),
        client.from('credit_sales').select('id,customer_id,total_paise,is_void').is('deleted_at', null),
        client.from('payments').select('id,customer_id,amount_paise').is('deleted_at', null),
      ]);
      setCustomers((c.data as Customer[]) || []);
      setProducts((p.data as Product[]) || []);
      setSales((s.data as Sale[]) || []);
      setPayments((pay.data as Payment[]) || []);
    } catch (e: any) {
      setError(e?.message || 'Failed to load data');
    } finally {
      setLoading(false);
    }
  }

  async function signIn(e: React.FormEvent) {
    e.preventDefault();
    if (!supabase) return;
    setError('');
    const { error: err } = await supabase.auth.signInWithPassword({ email, password });
    if (err) {
      setError(err.message);
      return;
    }
    setLoggedIn(true);
    await loadData(supabase);
  }

  async function signOut() {
    if (supabase) await supabase.auth.signOut();
    setLoggedIn(false);
    setCustomers([]);
    setProducts([]);
    setSales([]);
    setPayments([]);
  }

  const duesByCustomer = useMemo(() => {
    const map: Record<string, number> = {};
    for (const s of sales) {
      if (s.is_void) continue;
      map[s.customer_id] = (map[s.customer_id] || 0) + (s.total_paise || 0);
    }
    for (const p of payments) {
      map[p.customer_id] = (map[p.customer_id] || 0) - (p.amount_paise || 0);
    }
    return map;
  }, [sales, payments]);

  const totalPendingPaise = Object.values(duesByCustomer).reduce(
    (sum, v) => sum + (v > 0 ? v : 0),
    0
  );

  const formatRs = (paise: number) => `₹ ${(paise / 100).toFixed(2)}`;

  if (!url || !anon) {
    return (
      <main style={{ padding: 24, maxWidth: 720, margin: '0 auto' }}>
        <h1>MedTrack Admin</h1>
        <p>Set <code>NEXT_PUBLIC_SUPABASE_URL</code> and <code>NEXT_PUBLIC_SUPABASE_ANON_KEY</code> in Vercel environment variables (copy from .env.example) and redeploy.</p>
      </main>
    );
  }

  if (!loggedIn) {
    return (
      <main style={{ padding: 24, maxWidth: 420, margin: '40px auto' }}>
        <h1>MedTrack Admin</h1>
        <p>Sign in with your shop owner Supabase account.</p>
        <form onSubmit={signIn} style={{ display: 'grid', gap: 12 }}>
          <input
            type="email"
            placeholder="Email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            required
            style={{ padding: 10, borderRadius: 8, border: '1px solid #ccc' }}
          />
          <input
            type="password"
            placeholder="Password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            required
            style={{ padding: 10, borderRadius: 8, border: '1px solid #ccc' }}
          />
          {error && <div style={{ color: '#d32f2f' }}>{error}</div>}
          <button
            type="submit"
            style={{
              padding: 12,
              borderRadius: 8,
              border: 'none',
              background: '#2E7D32',
              color: '#fff',
              fontWeight: 600,
              cursor: 'pointer',
            }}
          >
            Sign In
          </button>
        </form>
      </main>
    );
  }

  return (
    <main style={{ padding: 24, maxWidth: 1100, margin: '0 auto' }}>
      <header style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 20 }}>
        <h1 style={{ margin: 0 }}>MedTrack Admin</h1>
        <div>
          <button onClick={() => supabase && loadData(supabase)} style={{ marginRight: 8, padding: '8px 12px', borderRadius: 8, border: '1px solid #ccc', background: '#fff', cursor: 'pointer' }}>
            Refresh
          </button>
          <button onClick={signOut} style={{ padding: '8px 12px', borderRadius: 8, border: '1px solid #ccc', background: '#fff', cursor: 'pointer' }}>
            Sign Out
          </button>
        </div>
      </header>

      {error && <div style={{ color: '#d32f2f', marginBottom: 12 }}>{error}</div>}
      {loading && <div>Loading...</div>}

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: 16, marginBottom: 24 }}>
        <div style={{ background: '#fff', padding: 20, borderRadius: 12 }}>
          <div style={{ fontSize: 13, color: '#666' }}>Total Pending</div>
          <div style={{ fontSize: 28, fontWeight: 700, color: '#2E7D32' }}>{formatRs(totalPendingPaise)}</div>
        </div>
        <div style={{ background: '#fff', padding: 20, borderRadius: 12 }}>
          <div style={{ fontSize: 13, color: '#666' }}>Customers</div>
          <div style={{ fontSize: 28, fontWeight: 700 }}>{customers.length}</div>
        </div>
        <div style={{ background: '#fff', padding: 20, borderRadius: 12 }}>
          <div style={{ fontSize: 13, color: '#666' }}>Products</div>
          <div style={{ fontSize: 28, fontWeight: 700 }}>{products.length}</div>
        </div>
      </div>

      <section style={{ marginBottom: 28 }}>
        <h2>Customers & Dues</h2>
        <div style={{ background: '#fff', borderRadius: 12, overflow: 'auto' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse' }}>
            <thead>
              <tr style={{ textAlign: 'left', borderBottom: '1px solid #eee' }}>
                <th style={{ padding: 12 }}>Name</th>
                <th style={{ padding: 12 }}>Phone</th>
                <th style={{ padding: 12, textAlign: 'right' }}>Balance</th>
              </tr>
            </thead>
            <tbody>
              {customers.map((c) => {
                const bal = duesByCustomer[c.id] || 0;
                return (
                  <tr key={c.id} style={{ borderBottom: '1px solid #f1f1f1' }}>
                    <td style={{ padding: 12 }}>{c.name}</td>
                    <td style={{ padding: 12 }}>{c.phone}</td>
                    <td style={{ padding: 12, textAlign: 'right', fontWeight: 600, color: bal > 0 ? '#d32f2f' : bal < 0 ? '#1976D2' : '#2E7D32' }}>
                      {formatRs(bal)}
                    </td>
                  </tr>
                );
              })}
              {customers.length === 0 && (
                <tr>
                  <td colSpan={3} style={{ padding: 16, color: '#666' }}>No customers yet.</td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>

      <section>
        <h2>Products</h2>
        <div style={{ background: '#fff', borderRadius: 12, overflow: 'auto' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse' }}>
            <thead>
              <tr style={{ textAlign: 'left', borderBottom: '1px solid #eee' }}>
                <th style={{ padding: 12 }}>Name</th>
                <th style={{ padding: 12 }}>Unit</th>
                <th style={{ padding: 12, textAlign: 'right' }}>Price</th>
                <th style={{ padding: 12, textAlign: 'right' }}>Stock</th>
              </tr>
            </thead>
            <tbody>
              {products.map((p) => (
                <tr key={p.id} style={{ borderBottom: '1px solid #f1f1f1' }}>
                  <td style={{ padding: 12 }}>{p.name}</td>
                  <td style={{ padding: 12 }}>{p.unit}</td>
                  <td style={{ padding: 12, textAlign: 'right' }}>{formatRs(p.price_paise)}</td>
                  <td style={{ padding: 12, textAlign: 'right' }}>{p.stock_qty}</td>
                </tr>
              ))}
              {products.length === 0 && (
                <tr>
                  <td colSpan={4} style={{ padding: 16, color: '#666' }}>No products yet.</td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>
    </main>
  );
}