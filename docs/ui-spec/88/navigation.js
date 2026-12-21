// The map supplies the route. The header owns its presentation and the return target.
(() => {
  function moveUp(button) {
    let group = button.parentElement
    button.remove()
    while (!group.children.length && !group.matches('.panel,.body')) {
      const outer = group.parentElement
      group.remove()
      group = outer
    }
    if (group.matches('.soc-grid,.act-grid')) {
      group.style.setProperty('--cols', group.children.length)
    }
  }

  // Lists enter on whole rows. Use the measured row boundaries even when
  // the board is scaled inside a comparison frame.
  function fitRows(body) {
    if (!body) return
    body.style.removeProperty('max-height')
    if (body.scrollHeight <= body.clientHeight) return
    const view = body.getBoundingClientRect()
    let last = 0
    for (const child of body.children) {
      const box = child.getBoundingClientRect()
      if (box.bottom > view.bottom + 0.1) {
        if (box.top < view.bottom && last >= view.height / 2) {
          body.style.maxHeight = Math.ceil(last * body.offsetHeight / view.height) + 'px'
        }
        break
      }
      last = box.bottom - view.top
    }
  }

  function mount(head, chain) {
    const [title, tag] = head.children
    const path = document.createElement('nav')
    path.setAttribute('aria-label', 'Breadcrumb')
    path.className = 'nav-path'
    title.classList.add('nav-title')
    title.setAttribute('aria-current', 'page')
    if (chain.some(step => step.label.toUpperCase() === tag.textContent.trim().toUpperCase())
        && !tag.querySelector('button')) tag.remove()

    const links = chain.map(({id, label}, i) => {
      const button = document.createElement('button')
      button.className = 'nav-link'
      button.dataset.go = id
      button.setAttribute('aria-label', 'Back to ' + label)
      button.title = label
      if (i === chain.length - 1) button.dataset.parent = id
      const text = document.createElement('span')
      text.textContent = label
      button.append(text)
      path.append(button)
      return button
    })
    head.classList.add('nav-head')
    head.prepend(path)

    const compact = head.closest('.compact')
    function fitPath() {
      if (!head.isConnected) return
      head.classList.remove('nav-wrap')
      path.classList.remove('nav-short')
      let first = compact ? links.length - 1 : 0
      links.forEach((link, i) => link.hidden = i < first)
      // Measure in logical panel pixels, independent of the viewer scale.
      while (head.scrollWidth > head.clientWidth && first < links.length - 1) {
        links[first++].hidden = true
      }
      if (head.scrollWidth > head.clientWidth) path.classList.add('nav-short')
      if (head.scrollWidth > head.clientWidth) head.classList.add('nav-wrap')
      fitRows(head.nextElementSibling)
    }
    fitPath()
    if (document.fonts.status !== 'loaded') document.fonts.ready.then(fitPath)
  }

  window.installNavigation = (scene, id, states) => {
    const panel = scene.querySelector('.panel')
    const head = panel?.querySelector('.head')
    if (!head || head.classList.contains('nav-head')) return
    const controls = Array.from(panel.querySelectorAll('.body button,.foot button'))
    const up = controls.filter(button => button.hasAttribute('data-up')
      || button.dataset.go && button.textContent.trim().toLowerCase() === 'back')
    const oldTarget = up[0]?.dataset.go || up[0]?.dataset.up || null
    const route = window.navInfo?.(id, oldTarget) || {}
    const trail = route.trail?.slice() || []
    if (route.title) head.firstElementChild.textContent = route.title
    if (!trail.length && oldTarget && states[oldTarget]) {
      trail.push({id:oldTarget, label:states[oldTarget].label})
    }
    if (!trail.length) return
    up.forEach(moveUp)
    mount(head, trail)
  }
})()
