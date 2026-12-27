# Render Once, Read Many — From 207 to 28 Milliseconds

Yes, it's true: my prediction was wrong.

I promised the average application processing time would come down from 207 to 27 milliseconds, but it only came down to 27.98 milliseconds. And the costs! The database has grown by a whopping 138%.

## The new architecture

Previously, every request for an article would result in the rendering of its Markdown content, Markdown being the source of truth.

Nothing terribly wrong with that, other than the fact that rendering Markdown is a relatively expensive operation.

In the new architecture, Markdown is rendered only once when an article is saved. The rendered content is stored in a newly created database column.

This means that the cost of rendering is shifted to the author saving the article. A visitor wanting to read the article is served the already rendered content, eliminating the need for Markdown rendering during normal read requests.

## The implementation

The column holding the Markdown content is still the source of truth. But before a new version of an article is stored in the database, its HTML representation is rendered and stored alongside the Markdown.

How I render Markdown may change over time. Pandoc itself may change, I may change its options, or I may change my HTML post-processing. To accommodate this, a `render_version` value is stored alongside the rendered HTML.

I've introduced a new module, `MySite::ArticleHTML`, which is responsible for managing these rendered representations.

When retrieving content, it checks two things:

- Is there a stored HTML representation?
- Was it rendered using the current render version?

If either condition is not met, the module renders the Markdown again and updates the stored representation. This means I don't necessarily have to regenerate all my articles whenever I change the rendering process.

There are a few additional considerations:

- Rendering takes place outside the database write transaction.
- A compare-and-set operation prevents concurrent updates from associating rendered HTML with the wrong source content.
- If rendering fails during a web request, the module falls back to the previously stored HTML or, if that is unavailable, escaped Markdown.
- The module reports hits, missing representations, stale representations and failed repairs for monitoring purposes.

Under normal circumstances, however, none of this repair logic is needed. Retrieving the rendered content is simply a database read.

Render once, read many.

## The whopping costs

There is no such thing as a free lunch!

Of course, the database increases in size. It now has to hold both the Markdown and the HTML:

| | Database size |
|---|---:|
| Before | 1,187,840 bytes |
| After | 2,830,336 bytes |
| Increase | 138.3% |

And I've added processing time to the save operation. Rendering does take time.

Both of which I can live with.

The increase in storage is impressive, of course, but the database is still under 3 MB. And most of it is in previous versions of articles. I do plan to implement a version squash in the future. But hey! It's just 3 MB of data!

And the extra processing time? Well, that's not actually an increase in overall processing time.

I've shifted the cost of rendering from the visitor to the author of an article. He (that means me) pays the price once per saved version, rather than having every visitor pay it again.

For 1,000 visits to an unchanged article, I've eliminated 999 render operations.

A trade-off I gladly make.

## What about the benchmark?

As you could read in the previous article [Measuring the Measurements](https://mysite.prjv.nl/article/measuring_the_measurements), I put a lot of effort into establishing a baseline. I can now repeat that benchmark using exactly the same five articles, the same script and the same 100 requests.

| Component | Before | After |
|---|---:|---:|
| Database | 1.34 ms | 1.26 ms |
| Template | 9.39 ms | 12.45 ms |
| Markdown | 180.26 ms | 0 ms |
| Other | 16.10 ms | 14.27 ms |
| **Total** | **207.08 ms** | **27.98 ms** |

<svg xmlns="http://www.w3.org/2000/svg"
     viewBox="0 0 680 240"
     style="width:100%;height:auto"
     role="img"
     aria-labelledby="perf-title perf-desc">

  <title id="perf-title">Request processing time</title>
  <desc id="perf-desc">
    Average request processing time decreased from
    207.08 to 27.98 milliseconds by eliminating
    request-time Markdown rendering, a reduction of 86.5%.
  </desc>

  <g font-family="system-ui, sans-serif" fill="currentColor">
    <text x="20" y="25" font-size="18" font-weight="bold">
      Request processing time
    </text>
    <text x="20" y="47" font-size="12" opacity=".7">
      Average over 100 requests · 5 articles
    </text>

    <!-- Grid -->
    <g stroke="currentColor" stroke-opacity=".13">
      <path d="M100 62 V168"/>
      <path d="M217.5 62 V168"/>
      <path d="M335 62 V168"/>
      <path d="M452.5 62 V168"/>
      <path d="M570 62 V168"/>
    </g>

    <!-- Axis -->
    <g font-size="11" text-anchor="middle">
      <text x="100" y="185">0</text>
      <text x="217.5" y="185">50</text>
      <text x="335" y="185">100</text>
      <text x="452.5" y="185">150</text>
      <text x="570" y="185">200</text>
    </g>
    <text x="620" y="185" font-size="11">ms</text>

    <!-- Before -->
    <text x="20" y="95" font-size="13">Before</text>

    <rect x="100" y="75" width="3.15" height="30"
          fill="#2563eb"/>
    <rect x="103.15" y="75" width="22.07" height="30"
          fill="#14b8a6"/>
    <rect x="125.22" y="75" width="423.61" height="30"
          fill="#f59e0b"/>
    <rect x="548.83" y="75" width="37.84" height="30"
          fill="#94a3b8"/>

    <text x="596" y="95" font-size="12" font-weight="bold">
      207.08 ms
    </text>

    <!-- After -->
    <text x="20" y="145" font-size="13">After</text>

    <rect x="100" y="125" width="2.96" height="30"
          fill="#2563eb"/>
    <rect x="102.96" y="125" width="29.26" height="30"
          fill="#14b8a6"/>
    <rect x="132.22" y="125" width="33.56" height="30"
          fill="#94a3b8"/>

    <text x="175" y="145" font-size="12" font-weight="bold">
      27.98 ms
    </text>

    <!-- Legend -->
    <g font-size="12">
      <rect x="100" y="211" width="12" height="12"
            rx="2" fill="#2563eb"/>
      <text x="118" y="221">Database</text>

      <rect x="235" y="211" width="12" height="12"
            rx="2" fill="#14b8a6"/>
      <text x="253" y="221">Template</text>

      <rect x="370" y="211" width="12" height="12"
            rx="2" fill="#f59e0b"/>
      <text x="388" y="221">Markdown</text>

      <rect x="505" y="211" width="12" height="12"
            rx="2" fill="#94a3b8"/>
      <text x="523" y="221">Other</text>
    </g>
  </g>
</svg>

An **86.5% reduction in average application processing time**.

Interestingly, despite the substantial increase in database size, database processing time has remained virtually unchanged.

Perhaps a more appealing way to visualise the difference? Here are the Grafana graphs of both test runs.

(image before)

(image after)

## The bonus

I had stopped using Markdown in article abstracts. Those were, in fact, the first indication that I needed to do something about Markdown rendering.

But I applied the same trick to the abstracts: storing both the Markdown and HTML versions in the database.

Abstracts are not the place for code blocks and such, but it's nice to be able to use bold and italics again. It makes for a more visually appealing abstract.

## What's next?

- Pages are still rendered at request time. They could benefit from the same approach.
- With server-side processing considerably faster, it's time to start looking at client-side performance.

Somewhere along the way, I managed to make MySite considerably faster, reintroduce a feature I had previously removed for performance reasons, and increase the size of my database by 138%.

I'm particularly pleased with that last achievement.
