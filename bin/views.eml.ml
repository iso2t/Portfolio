let page ~title ~canonical ~body =
  <!doctype html>
  <html lang="en">
    <head>
      <meta charset="utf-8">
      <meta name="color-scheme" content="dark">
      <meta name="theme-color" content="#1a1d21">
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <title><%s title %></title>
      <link rel="canonical" href="<%s canonical %>">
      <style><%s! Site_style.css %></style>
    </head>
    <body>
      <header class="masthead">
        <a href="/">iso2t</a>
        <a class="contact-link" href="/contact/">Contact</a>
      </header>
      <main>
        <%s! body %>
      </main>
      <footer>
        <a href="https://github.com/iso2t">GitHub</a>
      </footer>
    </body>
  </html>

let sitemap urls =
  <?xml version="1.0" encoding="UTF-8"?>
  <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
% List.iter (fun url ->
    <url><loc><%s url %></loc></url>
% ) urls;
  </urlset>

let post_date = function
  | None -> ""
  | Some { Post.text; timestamp = Some _ } ->
    <time class="post-date" datetime="<%s text %>"><%s text %></time>
  | Some { Post.text; timestamp = None } ->
    <span class="post-date"><%s text %></span>

let outline_item ~id ~label ~children =
  <li><a href="#<%s id %>"><%s label %></a><%s! children %></li>

let rec outline_list = function
  | [] -> ""
  | headings ->
    let items = List.map (fun { Markdown.id; label; children } ->
      outline_item ~id ~label ~children:(outline_list children)) headings in
    <ul><%s! String.concat "\n" items %></ul>

let page_outline = function
  | [] -> ""
  | headings ->
    <nav class="page-outline" aria-label="On this page">
      <details open>
        <summary>On this page</summary>
        <%s! outline_list headings %>
      </details>
    </nav>
    <script type="module" src="/outline.js"></script>

let article ~title ~date ~body ~headings ~directory ~anchor =
  <article>
    <header>
      <h1><%s title %></h1>
      <%s! post_date date %>
    </header>
    <%s! page_outline headings %>
    <div class="post-body">
      <%s! body %>
      <footer class="post-footer"><a href="/#<%s anchor %>">All <%s directory %></a></footer>
    </div>
  </article>

let entry_link ~route ~title ~date =
  <li>
    <a href="/<%s route %>"><span><%s title %></span> <%s! post_date date %></a>
  </li>

let writing_index ~anchor ~heading ~links =
  <nav class="writing-index" aria-labelledby="<%s anchor %>">
    <h1 id="<%s anchor %>"><%s heading %></h1>
    <ul><%s! links %></ul>
  </nav>

let contact ~games =
  <link rel="stylesheet" href="/contact/style.css">
  <section class="contact" aria-labelledby="contact-title" data-games="<%s games %>">
    <h1 id="contact-title">Contact</h1>
    <div class="verification">
      <div id="contact-intro">
        <p>Verify to view my email address.</p>
        <label class="human-check"><input type="checkbox" id="human-check" disabled> I’m human</label>
        <noscript><p>Enable JavaScript to start verification.</p></noscript>
      </div>
      <div id="contact-challenge" hidden>
        <h2 tabindex="-1">Additional verification required</h2>
        <div id="contact-game"></div>
        <button id="another-game" type="button" hidden>Try another method</button>
      </div>
      <div id="contact-result" hidden>
        <h2 tabindex="-1">Verification complete</h2>
        <p id="contact-verdict"></p>
        <div class="email-actions" hidden>
          <a id="contact-email"></a>
          <button id="copy-email" type="button">Copy email</button>
        </div>
        <button id="retry-email" type="button" hidden>Retrieve email again</button>
      </div>
      <p id="contact-status" role="status"></p>
    </div>
  </section>
  <script type="module" src="/contact/contact.js"></script>
