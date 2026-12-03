# free signals: https://194-242-56-10.sslip.io/m/gh
from pathlib import Path
import math
import numpy as np
import pandas as pd
ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "outputs" / "reproduction"
DATA = ROOT / "data/monthly"
PANEL = ROOT / "data/analysis/panel_clean.csv"
S16 = ROOT / "data/analysis/s16"
OUT = BASE
LOG = BASE
BASE.mkdir(parents=True, exist_ok=True)
LOGL = []
def log(*a):
    s = " ".join(str(x) for x in a); print(s); LOGL.append(s)

def ols_hc1(y, X, names):
    """y: (n,), X: (n,k) incl. const; 返回 OLS + HC1"""
    n, k = X.shape
    XtX_inv = np.linalg.inv(X.T @ X)
    b = XtX_inv @ X.T @ y
    resid = y - X @ b
    # HC1
    meat = X.T @ np.diag(resid ** 2) @ X
    V = XtX_inv @ meat @ XtX_inv * n / (n - k)
    se = np.sqrt(np.diag(V))
    t = b / se
    # two-sided p via normal
    p = 2 * (1 - np.array([0.5 * (1 + math.erf(abs(x) / math.sqrt(2))) for x in t]))
    r2 = 1 - (resid @ resid) / ((y - y.mean()) @ (y - y.mean()))
    adj = 1 - (1 - r2) * (n - 1) / (n - k)
    return dict(zip(names, b)), dict(zip(names, se)), dict(zip(names, t)), dict(zip(names, p)), r2, adj, n

def vif_for_sample(d, preds):
    x = d[preds].to_numpy(dtype=float)
    out = {}
    for j, name in enumerate(preds):
        y = x[:, j]
        z = np.delete(x, j, axis=1)
        z = np.column_stack([np.ones(len(z)), z])
        beta = np.linalg.lstsq(z, y, rcond=None)[0]
        resid = y - z @ beta
        r2 = 1 - (resid @ resid) / ((y - y.mean()) @ (y - y.mean()))
        out[name] = float(1 / (1 - r2))
    return out

def main():
    log('=' * 72); log('N5 media-density regression')
    dens = pd.read_csv(str(S16 / 'N5_gdelt_dyad_month.csv'), encoding='utf-8-sig')
    dens['ym'] = dens['ym'].astype(str)
    sub = dens[(dens['ym'] >= '2002-01') & (dens['ym'] <= '2019-03')].copy()
    country_dens = sub.groupby('country').agg(
        n_months=('ym', 'nunique'), articles_sum=('articles_sum', 'sum'),
        n_events=('n_events', 'sum'), conflict_events=('conflict_events', 'sum')).reset_index()
    country_dens['articles_month_mean'] = country_dens['articles_sum'] / country_dens['n_months']
    country_dens['conflict_share'] = country_dens['conflict_events'] / country_dens['n_events']
    country_dens['log_density'] = np.log(country_dens['articles_month_mean'])
    country_dens['log_events'] = np.log(country_dens['n_events'] / country_dens['n_months'])

    # 贸易额: 面板 2002-2019 平均
    pan = pd.read_csv(PANEL, encoding='utf-8-sig')
    pan['month'] = pd.to_datetime(pan['month'])
    pan = pan[(pan['month'] >= '2002-01-01') & (pan['month'] <= '2019-12-31')]
    trade = pan.groupby('Country').agg(trade_mean=('Trade_Total', 'mean'), n_trade=('Trade_Total', 'size')).reset_index()
    trade = trade.rename(columns={'Country': 'country'})
    trade['log_trade'] = np.log(trade['trade_mean'])

    # 波动率: GDELT 指数 2002-01..2019-03 的 SD 与月均绝对变化
    g = pd.read_csv(str(DATA / 'gdelt_scores.csv'), encoding='utf-8-sig')
    g = g[g['Index_Type'] == 'Aggregated'].rename(columns={'Partner': 'country', 'YearMonth': 'ym', 'Index_Value': 'score'})
    g['country'] = g['country'].astype(str).str.strip(); g['ym'] = g['ym'].astype(str).str[:7]
    g = g[(g['ym'] >= '2002-01') & (g['ym'] <= '2019-03')].dropna()
    vol = g.groupby('country').agg(sd_index=('score', 'std'),
                                   abs_change=('score', lambda s: s.diff().abs().mean()),
                                   mean_index=('score', 'mean')).reset_index()

    # 国别相关（自算, 与 S7b 一致）
    cc = pd.read_csv(str(S16 / 'R2_5_country_correlations.csv'), encoding='utf-8-sig')

    def fisher_z(r):
        return np.arctanh(np.clip(r, -0.999, 0.999))

    panels = {}
    for pair, tag in [('GDELT-ICEWS', 'gi'), ('GDELT-Phoenix', 'gp'), ('ICEWS-Phoenix', 'ip'),
                      ('GDELT-Tsinghua', 'gt'), ('ICEWS-Tsinghua', 'it'), ('Phoenix-Tsinghua', 'pt')]:
        d = cc[cc['pair'] == pair][['country', 'n_months', 'spearman']].copy()
        d['z'] = fisher_z(d['spearman'])
        panels[tag] = d
    # 三机器库均值
    m = panels['gi'][['country', 'z']].rename(columns={'z': 'z_gi'})
    for tag in ['gp', 'ip']:
        m = m.merge(panels[tag][['country', 'z']].rename(columns={'z': f'z_{tag}'}), on='country', how='inner')
    m['z_machine_mean'] = m[['z_gi', 'z_gp', 'z_ip']].mean(axis=1)
    base = country_dens.merge(trade, on='country', how='left').merge(vol, on='country', how='left')
    base = base.merge(m[['country', 'z_machine_mean']], on='country', how='left')
    base = base.merge(panels['gi'][['country', 'z']].rename(columns={'z': 'z_gi_only'}), on='country', how='left')
    base = base.merge(panels['gt'][['country', 'z', 'n_months']].rename(columns={'z': 'z_gt', 'n_months': 'n_gt'}),
                      on='country', how='left')
    base.to_csv(str(OUT / 'N5_country_panel.csv'), index=False, encoding='utf-8-sig')
    log(f'[panel] rows={len(base)} missing trade={base["log_trade"].isna().sum()} missing vol={base["sd_index"].isna().sum()}')

    specs = [('z_gi_only', 'GDELT-ICEWS', None),
             ('z_machine_mean', 'mechanical_mean_3pairs', None),
             ('z_gt', 'GDELT-Tsinghua', None)]
    preds = ['log_density', 'conflict_share', 'log_trade', 'sd_index']
    rows = []
    for dep, label, _ in specs:
        d = base.dropna(subset=[dep] + preds).copy()
        # 标准化（用于可比的 beta）
        Xcols = []
        for c in preds:
            sd = d[c].std(ddof=1)
            d['s_' + c] = (d[c] - d[c].mean()) / sd if sd > 0 else 0
            Xcols.append('s_' + c)
        X = np.column_stack([np.ones(len(d))] + [d[c].values for c in Xcols])
        y = d[dep].values
        b, se, t, p, r2, adj, n = ols_hc1(y, X, ['const'] + preds)
        vifs = vif_for_sample(d, preds)
        for name in preds + ['const']:
            rows.append(dict(dep=label, term=name, coef=b[name], se_HC1=se[name], t=t[name], p=p[name],
                             ci_lo=b[name] - 1.96 * se[name], ci_hi=b[name] + 1.96 * se[name],
                             coef_std=(b[name] * d[name].std(ddof=1) / d[dep].std(ddof=1)) if name != 'const' else np.nan, n=n, r2=r2, adj_r2=adj,
                             vif=(vifs[name] if name != 'const' else np.nan),
                             note='dep=Fisher-z of country Spearman; predictors standardized in *_std column'))
        log(f'[{label}] n={n} R2={r2:.3f} adjR2={adj:.3f}')
        log('  ' + ' | '.join(f'{name}: b={b[name]:.4f} se={se[name]:.4f} p={p[name]:.4f}' for name in preds))
    res = pd.DataFrame(rows)
    res.to_csv(str(OUT / 'N5_media_density.csv'), index=False, encoding='utf-8-sig')

    # 单变量相关矩阵
    corr_rows = []
    for dep, label, _ in specs:
        d = base.dropna(subset=[dep] + preds)
        for c in preds:
            r = np.corrcoef(d[c], d[dep])[0, 1]
            rho = np.corrcoef(pd.Series(d[c]).rank(), pd.Series(d[dep]).rank())[0, 1]
            corr_rows.append(dict(dep=label, var=c, pearson=r, spearman=rho, n=len(d)))
    cr = pd.DataFrame(corr_rows)
    cr.to_csv(str(OUT / 'N5_bivariate.csv'), index=False, encoding='utf-8-sig')
    log(''); log('Bivariate correlations:'); log(cr.to_string(index=False, float_format=lambda x: f'{x:.3f}'))
    log(''); log('Regression table:'); log(res.to_string(index=False, float_format=lambda x: f'{x:.4f}'))
    with open(str(LOG / '15_N5_regression.log'), 'w', encoding='utf-8') as f:
        f.write('\n'.join(LOGL))
    log('[done]')

if __name__ == '__main__':
    main()
