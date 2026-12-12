// Exact authorized production response, sampled 2026-12-12.
const livePublicCatalogJson = r'''
{
  "has_more": false,
  "items": [
    {
      "alternatives": [
        {
          "id": "a",
          "text": "Three"
        },
        {
          "id": "b",
          "text": "Four"
        },
        {
          "id": "c",
          "text": "Five"
        },
        {
          "id": "d",
          "text": "Six"
        }
      ],
      "id": "b086de0c-e4fa-43e4-a02b-6270894bd4d6",
      "language": "en",
      "origin": "supplied_by_creator",
      "prompt": "QA dummy: How many sides does a triangle have?",
      "question_version_id": "0c14dab5-7743-4c21-95b0-9fa854953f38",
      "source_quiz_tags": [],
      "source_quiz_title": "QA disposable public polygons 2026-12-12"
    }
  ],
  "limit": 20,
  "offset": 0
}
''';
