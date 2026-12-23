"""Synthetic, offline regression checks for public research in Athena 8."""
from pathlib import Path
import json
import runpy
import tempfile
import unittest
from unittest.mock import patch


class Research(unittest.TestCase):
    def setUp(self):
        app = runpy.run_path(str(Path(__file__).resolve().parents[1] / 'Athena.v8.1.py'))
        self.app = app['search_web'].__globals__
        self.addCleanup(self.app['RESEARCH_POOL'].shutdown, wait=True)
        self.sandbox = tempfile.TemporaryDirectory()
        self.addCleanup(self.sandbox.cleanup)
        self.root = Path(self.sandbox.name) / 'Athena'
        self.calls = []
        self.one = 'https://example.org/about'
        self.two = 'https://news.example.com/report'
        self.a = 'Bluefinch was founded by Miira Shah in 2019 as a small transport company.'
        self.b = 'In 2019, founder Miira Shah established Bluefinch to simplify commuting.'
        self.query = 'Mira Shah Blue Finch'
        self.article = {self.one: self.a, self.two: self.b}
        self.hits = [dict(title='Bluefinch', url=u, content=v) for u, v in self.article.items()]

    def web(self, term, page, token, *args):
        self.calls.append((term, page))
        if page:
            return dict(content=self.article.get(term, ''))
        return dict(results=self.hits)

    def research(self, mode='research', **extra):
        with patch.dict(self.app, online_request=self.web):
            return self.app['search_web'](dict(query=self.query, mode=mode, **extra), self.root)

    def test_second_spelling_recovers_correct_company_and_filters_nearby_names(self):
        def search(term, page, *args):
            if page or term == '"bluefinch" "shah"':
                return self.web(term, page, *args)
            return dict(results=[dict(url='https://other.example.fr/one', title='Park',
                                      content='Mira Khan sells houses at Bluefinch Park.')])
        with patch.dict(self.app, online_request=search):
            result = self.app['search_web'](dict(query=self.query, mode='search'), self.root)
        self.assertEqual(result['queries'], [self.query, '"bluefinch" "shah"'])
        self.assertEqual(result['checked'], 2)
        self.assertEqual(len(result['sources']), 2)
        self.assertIn('Miira Shah', result['sources'][0]['evidence'])
        self.assertEqual(result['audit'][-1]['state'], 'insufficient topic match')

    def test_event_agreement_and_disagreement(self):
        result = self.research()
        self.assertEqual(len(result['queries']), 3)
        check, = result['checks']
        self.assertEqual(check, dict(event='founding', status='agreement', values=['2019', '2019'], sources=[1, 2]))
        self.article[self.two] = self.b.replace('2019', '2018')
        check, = self.research()['checks']
        self.assertEqual(check['status'], 'conflict')
        self.assertEqual(check['values'], ['2019', '2018'])

    def test_copied_text_same_site_and_ambiguous_dates_do_not_add_support(self):
        self.article[self.two] = self.a
        result = self.research()
        self.assertEqual(len(result['sources']), 1)
        self.assertEqual(result['audit'][1]['state'], 'repeated text')
        self.assertFalse(result['checks'])
        self.article[self.two] = self.b+' In 2022 and 2024 Bluefinch launched new products.'
        self.article[self.one] += ' Bluefinch launched in 2024 in London.'
        self.assertEqual([x['event'] for x in self.research()['checks']], ['founding'])
        self.hits[1]['url'] = 'https://news.example.org/other'
        self.article[self.hits[1]['url']] = self.b
        self.assertFalse(self.research()['checks'])

    def test_search_and_page_limits_and_private_address_filter(self):
        for bad in ('http://example.org/blog', 'https://username@ex.org/path', 'https://127.0.0.1/x',
                    'https://team.internal/path', 'https://example.com/doc?token=hidden', 'file:///local'):
            self.assertFalse(self.app['research_url'](bad))
        self.assertEqual(self.app['research_url'](self.one+'?utm_source=news#top'), self.one)
        self.hits += [dict(url='https://publisher%d.org/path' % i, title=self.query, content=self.a) for i in range(10)]
        for mode, count in (('search', 3), ('research', 6)):
            self.calls.clear()
            self.research(mode)
            self.assertEqual(len([s for s,p in self.calls if p]), count)
            self.assertLessEqual(len([s for s,p in self.calls if not p]), 3 if mode=='research' else 2)

    def test_captcha_and_unavailable_pages_are_only_snippets(self):
        self.article = {self.one: 'Please verify you are human', self.two: 'Access denied'}
        result = self.research()
        self.assertEqual(result['checked'], 0)
        self.assertTrue(all(not r['read'] and r['kind']=='snippet only' for r in result['sources']))
        self.assertFalse(result['checks'])

    def test_no_match_no_automatic_substitution(self):
        self.hits = [dict(url=self.one, title='Unrelated', content='Luxury property development.')]
        self.article[self.one] = 'The development is a luxury apartment complex near a public park.'
        with self.assertRaisesRegex(self.app['UserIssue'], 'could not connect'):
            self.research()
        self.assertFalse(self.app['PENDING'])

    def test_cancel_stops_before_contact(self):
        with self.assertRaisesRegex(self.app['UserIssue'], 'cancelled'):
            self.app['collect_research'](self.query,True,'','ollama',self.web,lambda:True)
        self.assertFalse(self.calls)

    def test_saved_copy_can_be_reused_after_reload_without_keys(self):
        record = self.research(key='one-use-credential')
        saved = dict(action='put', title='Demo', id='example_v8', rev=0, question=self.query,
                     answer='Checked', pos=0, sent=11111, files=[record['id']])
        self.app['run_chat'](saved, self.root)
        chat = self.app['run_chat'](dict(action='load'), self.root)['chats'][0]
        self.assertEqual(chat['messages'][0]['files'][0], record)
        copy = self.app['media_api'](dict(action='reuse',id=record['id']), self.root)
        self.assertNotEqual(copy['id'], record['id'])
        self.assertTrue(copy['localCopy'])
        self.assertEqual(copy['checks'], record['checks'])
        data = self.app['PENDING'][copy['id']][1].decode()
        self.assertIn(self.one, data)
        self.assertNotIn('one-use-credential', data+json.dumps(chat))
        self.app['media_api'](dict(action='discard',id=copy['id']), self.root)
        self.assertEqual(self.app['media_api'](dict(action='original',id=record['id']), self.root).decode(), data)

    def test_credentials_cannot_cross_providers(self):
        with patch.dict('os.environ',{'OLLAMA_API_KEY':'local-token','FIRECRAWL_API_KEY':'','TAVILY_API_KEY':''}):
            for name in ('firecrawl','tavily'):
                with self.assertRaises(self.app['UserIssue']):
                    self.app['select_provider'](dict(provider=name))
            for provider,key in (('ollama','fc-sample'),('firecrawl','tvly-sample')):
                with self.assertRaises(self.app['UserIssue']):
                    self.app['select_provider'](dict(key=key,provider=provider))
            with self.assertRaises(ValueError):
                self.app['select_provider'](dict(provider='http://elsewhere.org'))

    def test_provider_http_contracts_and_no_silent_fallback(self):
        for name,host,search,page in (
            ('firecrawl','api.firecrawl.dev','/v2/search','/v2/scrape'),
            ('tavily','api.tavily.com','/search','/extract')
        ):
            with self.subTest(provider=name), patch('http.client.HTTPSConnection') as conn:
                client = conn.return_value
                response = client.getresponse.return_value
                response.status = 200
                search_data = {'data':{'web':[dict(url=self.one,description=self.a)]}} if name=='firecrawl' else {'results':[self.hits[0]]}
                page_data = {'data':{'markdown':self.a,'metadata':{'statusCode':200}}} if name=='firecrawl' else {'results':[dict(raw_content=self.a)]}
                response.read.side_effect = [json.dumps(v).encode() for v in (search_data,page_data)]
                request = self.app['provider_request']
                self.assertEqual(request(self.query,False,'sample',provider=name)['results'][0]['content'], self.a)
                self.assertEqual(request(self.one,True,'sample',provider=name)['content'], self.a)
                for call,route in zip(client.request.call_args_list, [search,page]):
                    self.assertEqual(call.args[:2], ('POST',route))
                    self.assertEqual(call.kwargs['headers']['Authorization'],'Bearer sample')
                    self.assertNotIn('sample', call.args[2].decode())
                self.assertEqual({call.args[0] for call in conn.call_args_list}, {host})
                response.status = 401
                with self.assertRaisesRegex(self.app['UserIssue'], 'declined'):
                    self.app['search_web'](dict(mode='research',provider=name,key='sample',query=self.query),self.root)
                self.assertEqual(client.request.call_count,3)

    def test_founder_lookup_requires_direct_attribution(self):
        query = 'Who is Miira Shah, founder of Bluefinch? Give me complete details with verified website links.'
        self.assertIn('"bluefinch" "shah"', self.app['research_queries'](query, True))
        subject = self.app['founder_subject'](query)
        self.assertTrue(self.app['founder_passage'](subject,self.a))
        self.assertFalse(self.app['founder_passage'](subject,'Miira Shah owns a studio.\nAlex founded Bluefinch.'))
        self.assertFalse(self.app['founder_passage'](subject,'Miira Shah never founded Bluefinch.'))
