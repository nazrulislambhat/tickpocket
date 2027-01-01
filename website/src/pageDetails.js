/** Sets the tab title, the description and the browser bar colour for a page. */
export function setPageDetails({ title, description, colour }) {
  document.title = title;
  document.querySelector('meta[name="description"]')?.setAttribute('content', description);
  document.querySelector('meta[name="theme-color"]')?.setAttribute('content', colour);
  document
    .querySelector('link[rel="canonical"]')
    ?.setAttribute('href', `https://tickpocket.com${window.location.pathname}`);
}
