# Measuring the Measurements — Where Does My Request Time Actually Go?

## Preface

MySite has a design flaw. I wrote about it in [Observability, SQLite en de verkeerde verdachte](/article/observability_sqlite_en_de_verkeerde_verdachte) and [Nog even over SQLite](/article/nog_even_over_sqlite). Both articles are in Dutch.

In short, every time someone requests an article, MySite renders its Markdown content. According to my earlier measurements, this accounted for about one-third of the request processing time.

I have an idea for solving this problem. I've called it `body_html`. I'll explain why in a minute.

But before implementing it, I wanted to establish a baseline. After all, how am I going to demonstrate that I've improved anything if I don't know how well it performs to begin with?

And that's when I discovered another problem.

I couldn't quite trust my measurements.

## Body_html

So what design flaw did I introduce?

In hindsight, it's actually pretty simple. I like Markdown for its simplicity, so that's the format I use to create my content. A browser, however, prefers HTML.

So I decided to convert Markdown into HTML whenever I presented an article, or a list of abstracts for that matter.

And this conversion takes time. Quite a bit of time, actually.

Every single request.

To make matters worse, I like my Markdown rich. Syntax highlighting for code blocks, tables, lists and all sorts of other goodies. The Perl Markdown modules I experimented with didn't quite deliver what I was looking for, so I decided to use Pandoc as an external parser.

Which, of course, introduces some additional overhead.

I first noticed the impact of this decision on my article listings. These contain the abstracts of a number of articles, each of which had to be rendered individually.

You can probably imagine what that did to the performance of an article listing.

Realizing that my abstracts contained hardly any Markdown to begin with, I decided to stop rendering them altogether. From then on, abstracts were stored as plain text.

This considerably improved the responsiveness of MySite. But the article body, which contains most of the Markdown, still had to be rendered by Pandoc.

There was room for further improvement.

At first, I investigated caching. Dancer2 offers all sorts of possibilities for implementing caching, but they all struck me as somewhat complicated solutions to a fairly simple problem.

And then I wondered why I was rendering the same Markdown over and over again in the first place.

An article doesn't change between requests. In fact, MySite already stores each version of an article separately.

So why not render the Markdown once, when I save a version of an article, and store the resulting HTML in the database alongside the original Markdown?

Whenever someone requests the article, I simply retrieve the HTML.

All I need to store it is an additional column in the database.

`body_html`. Hence the name.

As an added bonus, I could even reintroduce Markdown for my abstracts.

## Measuring the measurements

But I didn't build an entire observability infrastructure, including Prometheus, Loki and Grafana, just to make an educated guess. I should be able to demonstrate why this change is necessary and, more importantly, measure its impact.

Using Dancer2 hooks and some additional instrumentation, I implemented a number of timers throughout my application. I could measure the time spent processing an HTTP request, rendering templates, converting Markdown to HTML and even executing individual database queries.

I've described this in more detail in [previous article].

The application exposes these measurements in two ways.

- Counters and histograms exposed through a metrics endpoint for Prometheus to scrape.
- Structured log entries collected by Loki, allowing me to examine individual requests.

So far, so good. I had the infrastructure, the instrumentation and some pretty nice dashboards.

Unfortunately, some of the numbers on those dashboards didn't quite make sense.

## Counting time twice

The first problem was fairly obvious. Or at least part of it was.

Markdown rendering was done from within a template. Consequently, the time spent rendering Markdown was also included in the time spent rendering that template.

I had already recognized this and compensated for it by subtracting the Markdown rendering time from the total template rendering time.

What I hadn't realized was that I was doing exactly the same thing with database queries.

While preparing the template, I was retrieving recent articles, categories, article counts and keywords for the sidebar. Each of these queries was measured individually, but the template timer was already running.

I was, yet again, counting the same time twice.

And simply subtracting all database query time wouldn't solve the problem either. Some queries were executed before template rendering even started.

What I needed was a way to distinguish between *inclusive* and *exclusive* execution time.

The solution turned out to be something I learned about a long time ago.

A stack.

At the start of each request, I create a new timing object. Whenever an operation starts, it is pushed onto the stack. When it finishes, it is popped off again.

```mermaid
flowchart TD
    A[HTTP request] --> B[Database query]
    A --> C[Template rendering]
    C --> D[Sidebar queries]
    C --> E[Markdown rendering]
    C --> F[Template processing]

    style B fill:#4472c4,color:#fff
    style D fill:#4472c4,color:#fff
    style E fill:#398457,color:#fff
    style F fill:#bf821f,color:#fff
```

Each operation keeps track of its own elapsed time and the time spent in its children. Subtracting the latter from the former gives me its exclusive execution time.

The nice thing about this approach is that the timing mechanism doesn't need to know anything about templates, Markdown or database queries. It simply keeps track of nested operations.

The HTTP request itself is also an operation on the stack. Whatever time remains after accounting for its children is reported as *Other*.

This includes things like routing, application logic and whatever else I haven't bothered to instrument yet.

And as a bonus, I now have a very simple consistency check. The sum of all exclusive execution times should equal the total request processing time.

Every single time.

Of course, this doesn't tell me whether I've attributed the time to the right component. If I forget to instrument something, it will simply end up contributing to the exclusive time of its parent.

But at least I'm no longer counting it twice.

## Measuring a moving target

The second problem was a little more subtle.

At some point, I noticed that my numbers didn't quite add up. The number of database queries reported by my query counter didn't always match the number of observations in the corresponding histogram.

How could that be? Both measurements were supposed to originate from the same event.

The answer was concurrency.

My application runs multiple workers, all updating the same set of counters in Memcached. Meanwhile, Prometheus periodically requests a snapshot of those counters through the metrics endpoint.

There were two things I had failed to take into account.

Multiple workers could interfere with each other's updates, causing increments to be lost. And while I was collecting the individual values needed to construct a histogram, other workers were happily updating them.

I was measuring a moving target.

I addressed this by using atomic increments and changing the way I stored histogram observations.

Each observation now increments a single, non-cumulative bucket. The cumulative buckets and the total observation count are calculated from those same values when the metrics are requested.

This doesn't give me a perfectly synchronized snapshot of the application, but it does guarantee that the reported histogram count matches its cumulative `+Inf` bucket.

One less reason to distrust my measurements.

## Comparing apples and oranges

There was one more problem.

This time there was nothing wrong with the instrumentation. The problem was sitting in front of the dashboard.

I was comparing the average execution time of a database query with the average processing time of an HTTP request.

Both numbers were perfectly valid. Unfortunately, they answered two different questions.

If a database query takes 1 millisecond to execute and I execute 20 queries while processing a request, the database contributes 20 milliseconds to that request.

Pretty obvious when you put it like that.

What I was actually interested in was the average contribution of each component to the processing time of an HTTP request.

This meant using the same denominator for all components — the number of requests with a valid timing breakdown.

Another lesson learned. Having the right metrics doesn't necessarily mean you're asking them the right questions.

## Establishing a baseline

With my instrumentation in order, I could finally get back to the problem at hand. Establishing a decent baseline.

I already have a Grafana dashboard showing me the breakdown of request processing time. So why not take a screenshot before and after implementing `body_html` and be done with it?

*[Screenshot of the regular traffic breakdown]*

Well, there are a couple of problems with this approach.

- MySite isn't exactly a high-traffic website. In fact, most of its traffic comes from crawlers, which have their own ideas about which pages are interesting.
- I had noticed that some articles took considerably longer to process than others.

If I wanted to measure the impact of this architectural change, I would need a reproducible workload.

So I selected five articles and wrote a small Bash script that cycled through them 20 times, waiting two seconds between requests.

Giving me a total of 100 requests.

I even gave the script its own User-Agent, `MySite-Benchmark/1.0`, allowing me to isolate these requests in Loki.

On the client side, curl reported the Time to First Byte (TTFB) and the total transfer time.

Interestingly enough, there appears to be a considerable difference between the application's processing time and the Time to First Byte. That deserves some investigation of its own. I'll leave that for another article.

For now, I'll focus on what happens inside MySite.

On the server side, MySite reported how much time was spent processing each request, broken down into four components.

- **Database** — executing database queries.
- **Template** — rendering templates, excluding measured child operations.
- **Markdown** — converting Markdown into HTML using Pandoc.
- **Other** — the remaining application processing time.

I was particularly interested in the Markdown component. After all, that's the component I'm trying to eliminate from the request.

The benchmark was performed on December 21, 2026, using MySite v0.2.2.

For those interested, the benchmark script and the individual measurements are available on [GitHub](INSERT_GITHUB_URL).

## The results

All 100 requests returned an HTTP status of 200. All 100 requests also produced a valid timing breakdown.

Each request involved 18 database queries, one template rendering operation and one Markdown rendering operation.

So what did I find?

The following table shows the average execution times in milliseconds for each article, based on 20 requests per article.

| Article | Database | Template | Markdown | Other | Total |
|---|---:|---:|---:|---:|---:|
| Why I moved from k3s to Talos | 1.37 | 9.51 | 41.50 | 15.67 | 68.04 |
| Observability, SQLite en de verkeerde verdachte | 1.36 | 9.47 | 50.64 | 16.08 | 77.55 |
| Nog even over SQLite | 1.30 | 9.51 | 272.86 | 17.37 | 301.04 |
| From distribution lists to a rule evaluation engine | 1.34 | 9.29 | 268.07 | 15.52 | 294.22 |
| Van BilboWasHere tot JSON-LD | 1.31 | 9.18 | 268.22 | 15.84 | 294.55 |
| **Average** | **1.34** | **9.39** | **180.26** | **16.10** | **207.08** |

Well, what do you think about that?

Remember that one-third of the request processing time I mentioned at the beginning of this article?

Apparently, I had been rather optimistic.

For this particular workload, Markdown rendering accounted for approximately **87% of the total application processing time**.

Granted, my earlier measurements were based on a different workload. Still, I hadn't quite expected this.

And SQLite?

Executing 18 database queries took approximately 1.3 milliseconds on average.

I think I can safely rule out SQLite as a suspect by now.

Just for the fun of it, I went back to Grafana to see what Prometheus had recorded during the benchmark.

*[Screenshot of the benchmark breakdown]*

According to the dashboard, Markdown rendering accounted for 86.5% of the total measured processing time. My analysis of the individual request logs in Loki came up with 87.05%.

Considering that Prometheus also includes regular traffic and the dashboard uses a rolling window, I'd say that's close enough.

Both originate from the same instrumentation, of course. But at least my two ways of collecting and presenting the data appear to agree.

I'm beginning to trust my measurements.

## What if?

In Dutch, we have an expression that literally translates into *calculating yourself rich*.

I know. It doesn't quite survive translation.

But let's do just that.

What would happen if I simply removed the Markdown rendering time from the equation?

| Article | Application (ms) | Markdown (ms) | Remaining (ms) |
|---|---:|---:|---:|
| Why I moved from k3s to Talos | 68.04 | 41.50 | 26.55 |
| Observability, SQLite en de verkeerde verdachte | 77.55 | 50.64 | 26.91 |
| Nog even over SQLite | 301.04 | 272.86 | 28.18 |
| From distribution lists to a rule evaluation engine | 294.22 | 268.07 | 26.15 |
| Van BilboWasHere tot JSON-LD | 294.55 | 268.22 | 26.33 |
| **Average** | **207.08** | **180.26** | **26.82** |

Now how do you like that?

Five different articles. Considerably different processing times. And yet, once I subtract the time spent rendering Markdown, they all end up somewhere between 26 and 29 milliseconds.

I find that almost more interesting than the 87%.

The slowest article takes more than four times as long to process as the fastest one. Remove Markdown rendering from the equation and the difference between the fastest and slowest remaining processing times is barely two milliseconds.

Apparently, almost the entire difference in processing time between these articles can be attributed to Markdown rendering.

Which raises another interesting question.

Why does Pandoc take about 40 milliseconds to render one article and more than 270 milliseconds to render another?

I have some ideas about that as well.

But I'm getting sidetracked again.

## Setting expectations

Based on these measurements, I would expect the implementation of `body_html` to bring the average application processing time for this workload down from approximately 207 milliseconds to somewhere around 27 milliseconds.

A reduction of roughly 87%.

Of course, retrieving HTML from the database instead of Markdown might introduce some additional overhead. And there may be other factors I haven't taken into account yet.

I do have some experience in overlooking things, as you may have gathered by now.

But at least I have a baseline, a reproducible workload and a prediction.

All I have to do now is implement the change.

And measure it.
