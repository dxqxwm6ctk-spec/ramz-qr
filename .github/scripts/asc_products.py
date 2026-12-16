#!/usr/bin/env python3
"""ينشئ منتجات رَمز برو في App Store Connect (أو بيعرض الخطة بس بوضع التجربة).

ما بيعدّل ولا بيحذف إشي موجود: أي منتج موجود بنفس المعرّف بيتخطّاه.
الاستعمال: asc_products.py KEY_ID ISSUER_ID KEY_PATH BUNDLE_ID (--create)
"""
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

BASE = 'https://api.appstoreconnect.apple.com'
GROUP_NAME = 'Ramz Pro'
SUBS = [
    # productId, reference name, period, group level, USD price, trial
    ('com.alhasan.ramz.pro.yearly', 'Ramz Pro Yearly', 'ONE_YEAR', 1, '14.99', True),
    ('com.alhasan.ramz.pro.monthly', 'Ramz Pro Monthly', 'ONE_MONTH', 2, '2.99', False),
]
LIFETIME = ('com.alhasan.ramz.pro.lifetime', 'Ramz Pro Lifetime', '29.99')
GROUP_L10N = {'ar-SA': 'رَمز برو', 'en-US': 'Ramz Pro'}
SUB_L10N = {
    'com.alhasan.ramz.pro.yearly': {
        'ar-SA': ('رَمز برو سنوي', 'كل القوالب، بدون علامة، وطباعة عالية الجودة'),
        'en-US': ('Ramz Pro Yearly', 'All templates, no watermark, print quality'),
    },
    'com.alhasan.ramz.pro.monthly': {
        'ar-SA': ('رَمز برو شهري', 'كل القوالب، بدون علامة، وطباعة عالية الجودة'),
        'en-US': ('Ramz Pro Monthly', 'All templates, no watermark, print quality'),
    },
}
LIFE_L10N = {
    'ar-SA': ('رَمز برو مدى الحياة', 'كل مزايا برو بدفعة وحدة، بدون اشتراك'),
    'en-US': ('Ramz Pro Lifetime', 'Every Pro feature, one payment, no subscription'),
}


class Api:
    def __init__(self, key_id, issuer, key_path):
        self.key_id, self.issuer = key_id, issuer
        self.key = open(key_path).read()
        self._tok, self._exp = None, 0

    def token(self):
        now = int(time.time())
        if not self._tok or now > self._exp - 60:
            self._exp = now + 15 * 60
            self._tok = jwt.encode(
                {'iss': self.issuer, 'iat': now, 'exp': self._exp,
                 'aud': 'appstoreconnect-v1'},
                self.key, algorithm='ES256',
                headers={'kid': self.key_id, 'typ': 'JWT'})
        return self._tok

    def call(self, method, path, body=None):
        url = path if path.startswith('http') else BASE + path
        data = json.dumps(body).encode() if body is not None else None
        for attempt in range(5):
            req = urllib.request.Request(url, data=data, method=method, headers={
                'Authorization': 'Bearer ' + self.token(),
                'Content-Type': 'application/json'})
            try:
                with urllib.request.urlopen(req) as r:
                    raw = r.read()
                    return json.loads(raw) if raw else {}
            except urllib.error.HTTPError as e:
                text = e.read().decode(errors='replace')
                if e.code == 429 or e.code >= 500:
                    time.sleep(2 * (attempt + 1))
                    continue
                raise SystemExit(f'::error::{method} {path} -> {e.code}\n{text}')
        raise SystemExit(f'::error::{method} {path} kept failing')

    def get_all(self, path):
        out, url = [], path
        while url:
            page = self.call('GET', url)
            out += page.get('data', [])
            url = page.get('links', {}).get('next')
        return out

    def post(self, typ, attributes=None, rel=None, included=None):
        body = {'data': {'type': typ}}
        if attributes:
            body['data']['attributes'] = attributes
        if rel:
            body['data']['relationships'] = {
                k: {'data': v} for k, v in rel.items()}
        if included:
            body['included'] = included
        path = '/v2/inAppPurchases' if typ == 'inAppPurchases' else '/v1/' + typ
        return self.call('POST', path, body)['data']


def ref(typ, id_):
    return {'type': typ, 'id': id_}


def price_point(points, usd):
    for p in points:
        if p['attributes']['customerPrice'] == usd:
            return p
    raise SystemExit(f'::error::No US price point for ${usd}')


def main():
    key_id, issuer, key_path, bundle = sys.argv[1:5]
    create = '--create' in sys.argv
    api = Api(key_id, issuer, key_path)
    apps = api.get_all('/v1/apps?filter[bundleId]=' + urllib.parse.quote(bundle))
    if not apps:
        raise SystemExit(f'::error::No app with bundle id {bundle}')
    app = apps[0]['id']
    print(f'App: {apps[0]["attributes"]["name"]} ({app})')

    groups = api.get_all(f'/v1/apps/{app}/subscriptionGroups?limit=50')
    existing_subs = {}
    for g in groups:
        for s in api.get_all(f'/v1/subscriptionGroups/{g["id"]}/subscriptions?limit=50'):
            existing_subs[s['attributes']['productId']] = s
    iaps = {i['attributes']['productId']: i
            for i in api.get_all(f'/v1/apps/{app}/inAppPurchasesV2?limit=200')}
    print('Existing groups:', [g['attributes']['referenceName'] for g in groups])
    print('Existing subscriptions:', sorted(existing_subs))
    print('Existing in-app purchases:', sorted(iaps))

    group = next((g for g in groups
                  if g['attributes']['referenceName'] == GROUP_NAME), None)
    plan = []
    if not group:
        plan.append(f'Subscription group "{GROUP_NAME}" (ar-SA, en-US names)')
    for pid, name, period, level, usd, trial in SUBS:
        if pid not in existing_subs:
            plan.append(f'Subscription {pid} {period} ${usd}'
                        + (' + 3-day free trial' if trial else '')
                        + ', all territories')
    if LIFETIME[0] not in iaps:
        plan.append(f'Non-consumable {LIFETIME[0]} ${LIFETIME[2]}, all territories')
    print('\nWill create:' if create else '\nWould create (dry run):')
    for line in plan or ['nothing, everything exists']:
        print('  -', line)
    if not create or not plan:
        return

    territories = [ref('territories', t['id'])
                   for t in api.get_all('/v1/territories?limit=200')]
    print(f'{len(territories)} territories')

    if not group:
        group = api.post('subscriptionGroups', {'referenceName': GROUP_NAME},
                         {'app': ref('apps', app)})
        for loc, n in GROUP_L10N.items():
            api.post('subscriptionGroupLocalizations', {'name': n, 'locale': loc},
                     {'subscriptionGroup': ref('subscriptionGroups', group['id'])})
        print('Created group', group['id'])

    for pid, name, period, level, usd, trial in SUBS:
        if pid in existing_subs:
            continue
        sub = api.post('subscriptions', {
            'name': name, 'productId': pid, 'subscriptionPeriod': period,
            'familySharable': False, 'groupLevel': level},
            {'group': ref('subscriptionGroups', group['id'])})
        sid = sub['id']
        for loc, (n, d) in SUB_L10N[pid].items():
            api.post('subscriptionLocalizations',
                     {'name': n, 'description': d, 'locale': loc},
                     {'subscription': ref('subscriptions', sid)})
        api.post('subscriptionAvailabilities', {'availableInNewTerritories': True},
                 {'subscription': ref('subscriptions', sid),
                  'availableTerritories': territories})
        us = price_point(api.get_all(
            f'/v1/subscriptions/{sid}/pricePoints?filter[territory]=USA&limit=200'), usd)
        points = [us] + api.get_all(
            f'/v1/subscriptionPricePoints/{us["id"]}/equalizations?limit=200')
        for p in points:
            api.post('subscriptionPrices', {'preserveCurrentPrice': False},
                     {'subscription': ref('subscriptions', sid),
                      'subscriptionPricePoint': ref('subscriptionPricePoints', p['id'])})
        print(f'Created {pid} ({sid}) with {len(points)} territory prices')
        if trial:
            for t in territories:
                api.post('subscriptionIntroductoryOffers', {
                    'duration': 'THREE_DAYS', 'offerMode': 'FREE_TRIAL',
                    'numberOfPeriods': 1},
                    {'subscription': ref('subscriptions', sid), 'territory': t})
            print('  3-day free trial added')

    pid, name, usd = LIFETIME
    if pid not in iaps:
        iap = api.post('inAppPurchases', {
            'name': name, 'productId': pid, 'inAppPurchaseType': 'NON_CONSUMABLE',
            'familySharable': False}, {'app': ref('apps', app)})
        iid = iap['id']
        for loc, (n, d) in LIFE_L10N.items():
            api.post('inAppPurchaseLocalizations',
                     {'name': n, 'description': d, 'locale': loc},
                     {'inAppPurchaseV2': ref('inAppPurchases', iid)})
        api.post('inAppPurchaseAvailabilities', {'availableInNewTerritories': True},
                 {'inAppPurchase': ref('inAppPurchases', iid),
                  'availableTerritories': territories})
        us = price_point(api.get_all(
            f'/v2/inAppPurchases/{iid}/pricePoints?filter[territory]=USA&limit=200'), usd)
        api.post('inAppPurchasePriceSchedules', None, {
            'inAppPurchase': ref('inAppPurchases', iid),
            'baseTerritory': ref('territories', 'USA'),
            'manualPrices': [ref('inAppPurchasePrices', '${p1}')]},
            included=[{'type': 'inAppPurchasePrices', 'id': '${p1}',
                       'attributes': {'startDate': None},
                       'relationships': {'inAppPurchasePricePoint': {
                           'data': ref('inAppPurchasePricePoints', us['id'])}}}])
        print(f'Created {pid} ({iid})')
    print('\nDone. Each product still needs a review screenshot in App Store Connect.')


if __name__ == '__main__':
    main()
