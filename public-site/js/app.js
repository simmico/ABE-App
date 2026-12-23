(function () {
  'use strict';

  const API_BASE = 'https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net';
  const WEB_APP_URL = 'https://abe-beauty-sa-6cc5a.web.app';
  const MIN_BASE_PRICE_ZAR = 250;
  const MAX_CHAIR_FEE_RATIO = 0.35;
  const EMAIL_PATTERN = /^[^\s@<>]{1,64}@[^\s@<>]{1,128}\.[A-Za-z]{2,24}$/;
  const SA_PHONE_PATTERN = /^(\+27|0)[1-9][0-9]{8}$/;
  const LAUNCH_CITIES = new Set(['CPT', 'JHB']);
  const ALLOWED_VENUE_TYPES = new Set(['verified_studio', 'partner_salon_chair']);
  const RESIDENTIAL_TERMS = [
    'house call',
    'house_call',
    'housecall',
    'home visit',
    'home_visit',
    'residential',
    'private home',
    'client address',
    'mobile tech',
  ];

  const SEED_SHOWCASE = [
    {
      id: 'vc_cpt_01',
      title: 'Sculpted Almond BIAB & Micro French',
      techName: 'Nadia Jacobs',
      tierLabel: 'Certified Pro ★',
      city: 'CPT',
      venueName: 'Atelier Rose Studio, Sea Point',
      priceZar: 450,
      durationMins: 90,
      image: '/assets/looks/nadia_biab_french.jpg',
      alt: 'Sculpted almond BIAB manicure with delicate micro French tips on warm linen',
    },
    {
      id: 'vc_jhb_01',
      title: 'Champagne Pearl Glazed Gel-X',
      techName: 'Lerato Khumalo',
      tierLabel: 'Certified Pro ★',
      city: 'JHB',
      venueName: 'House of Alabaster, Rosebank',
      priceZar: 520,
      durationMins: 105,
      image: '/assets/looks/nadia_chrome_stiletto.jpg',
      alt: 'Champagne pearl glazed chrome almond nails holding a ceramic mug in morning light',
    },
    {
      id: 'vc_cpt_02',
      title: 'Soft Blush Baby Boomer Gel Overlay',
      techName: 'Amina Abrahams',
      tierLabel: 'Verified Tech',
      city: 'CPT',
      venueName: 'Cavendish Lane Nail Bar, Claremont',
      priceZar: 390,
      durationMins: 75,
      image: '/assets/looks/amina_blush_ombre.jpg',
      alt: 'Soft blush baby boomer ombre gel manicure resting on natural linen',
    },
    {
      id: 'vc_jhb_02',
      title: 'Amber Tortoiseshell & Nude BIAB Set',
      techName: 'Thando Mokoena',
      tierLabel: 'Verified Tech',
      city: 'JHB',
      venueName: 'Champagne Beauty Collective, Bryanston',
      priceZar: 480,
      durationMins: 95,
      image: '/assets/looks/thando_tortoiseshell.jpg',
      alt: 'Amber tortoiseshell accent nails paired with glossy nude almond gel',
    },
    {
      id: 'vc_jhb_03',
      title: 'Deep Espresso & 24k Gold Leaf Gel',
      techName: 'Zanele Dlamini',
      tierLabel: 'Certified Pro ★',
      city: 'JHB',
      venueName: 'Studio Sandton, Melrose Arch',
      priceZar: 460,
      durationMins: 85,
      image: '/assets/looks/amina_gold_foil.jpg',
      alt: 'Deep espresso gel manicure with delicate gold leaf accents on travertine stone',
    },
    {
      id: 'vc_cpt_03',
      title: 'Sheer Rose Natural BIAB Manicure',
      techName: 'Claire van der Merwe',
      tierLabel: 'Verified Tech',
      city: 'CPT',
      venueName: 'Kloof Street Nail Atelier, Gardens',
      priceZar: 340,
      durationMins: 60,
      image: '/assets/looks/nadia_sheer_rose.jpg',
      alt: 'Clean sheer rose builder gel manicure resting on sunlit travertine',
    },
  ];

  function sanitiseText(raw, maxLength) {
    if (typeof raw !== 'string') return '';
    let cleaned = raw;
    let prev;
    let passes = 0;
    do {
      prev = cleaned;
      cleaned = cleaned
        .replace(/<\s*script[^>]*>[\s\S]*?<\s*\/\s*script\s*>/gi, '')
        .replace(/<\s*style[^>]*>[\s\S]*?<\s*\/\s*style\s*>/gi, '')
        .replace(/\bon[a-z]+\s*=\s*("[^"]*"|'[^']*'|[^\s>]+)/gi, '')
        .replace(/<[^>]*>/g, '')
        .replace(/(javascript|vbscript|data)\s*:/gi, '')
        .replace(/\u2014/g, '-')
        .replace(/&lt;|&gt;/gi, '')
        .trim();
      passes++;
    } while (cleaned !== prev && passes < 5);

    if (cleaned.length > maxLength) {
      cleaned = cleaned.slice(0, maxLength).trim();
    }
    return cleaned;
  }

  function hasResidentialTerm(text) {
    const lower = sanitiseText(text, 240).toLowerCase();
    return RESIDENTIAL_TERMS.some((term) => lower.includes(term));
  }

  function isValidEmail(rawEmail) {
    const email = sanitiseText(String(rawEmail || ''), 160).toLowerCase();
    return EMAIL_PATTERN.test(email);
  }

  function normaliseSaPhone(rawPhone) {
    return sanitiseText(String(rawPhone || ''), 32).replace(/[\s()-]/g, '');
  }

  function isValidSaPhone(rawPhone) {
    return SA_PHONE_PATTERN.test(normaliseSaPhone(rawPhone));
  }

  function validateBasePriceRange(rawValue) {
    const cleaned = sanitiseText(String(rawValue || ''), 40);
    if (!cleaned) {
      return {
        valid: false,
        message: 'Please enter your typical base look price (minimum R250, e.g. R380 - R650).',
      };
    }
    if (/^\s*-\s*\d/.test(cleaned)) {
      return {
        valid: false,
        message: 'Base price cannot be negative. Minimum catalogue look price is R250.',
      };
    }
    const normalised = cleaned.replace(/(\d),(?=\d{3}\b)/g, '$1');
    const matches = normalised.match(/\d+(?:\.\d+)?/g);
    if (!matches || matches.length === 0) {
      return {
        valid: false,
        message: 'Please include a Rand amount (minimum R250, e.g. R380 - R650).',
      };
    }
    const numbers = matches.map(Number).filter((n) => Number.isFinite(n));
    if (numbers.length === 0) {
      return {
        valid: false,
        message: 'Please include a valid Rand amount (minimum R250).',
      };
    }
    const minPriceZar = Math.min(...numbers);
    if (minPriceZar < MIN_BASE_PRICE_ZAR) {
      return {
        valid: false,
        message: 'Minimum look base price is R250 (Glossit catalogue floor).',
      };
    }
    return {
      valid: true,
      minPriceZar,
      maxPriceZar: Math.max(...numbers),
    };
  }

  function validateTechField(fieldName, payload) {
    switch (fieldName) {
      case 'fullName':
        return payload.fullName.length >= 2
          ? ''
          : 'Please enter your full name (at least 2 characters).';
      case 'instagramHandle':
        return payload.instagramHandle.length >= 2
          ? ''
          : 'Please enter your Instagram or TikTok handle.';
      case 'city':
        return LAUNCH_CITIES.has(payload.city)
          ? ''
          : 'Please select Cape Town (CPT) or Johannesburg (JHB).';
      case 'email':
        return isValidEmail(payload.email)
          ? ''
          : 'Please enter a valid email address.';
      case 'phone':
        return isValidSaPhone(payload.phone)
          ? ''
          : 'Please enter a valid 10-digit South African mobile number (e.g. 082 000 0000).';
      case 'venueType':
        return ALLOWED_VENUE_TYPES.has(payload.venueType)
          ? ''
          : 'Please choose a commercial venue type.';
      case 'basePriceRangeZar': {
        const priceCheck = validateBasePriceRange(payload.basePriceRangeZar);
        return priceCheck.valid ? '' : priceCheck.message;
      }
      case 'venueName':
        if (payload.venueName.length < 2) {
          return 'Please enter your commercial studio or salon name.';
        }
        return hasResidentialTerm(payload.venueName)
          ? 'Strict Venue-Only Policy: residential house calls are not permitted.'
          : '';
      case 'venueAddress':
        if (payload.venueAddress.length < 5) {
          return 'Please enter your commercial street address.';
        }
        return hasResidentialTerm(payload.venueAddress)
          ? 'Strict Venue-Only Policy: residential house calls are not permitted.'
          : '';
      case 'specialty':
        return payload.specialty.length >= 2
          ? ''
          : 'Please list your signature nail sets.';
      case 'popiaConsent':
        return payload.popiaConsent === true
          ? ''
          : 'Please accept the POPIA privacy and commercial venue terms.';
      default:
        return '';
    }
  }

  function validateSalonField(fieldName, payload) {
    switch (fieldName) {
      case 'salonName':
        if (payload.salonName.length < 2) {
          return 'Please enter your salon business name.';
        }
        return hasResidentialTerm(payload.salonName)
          ? 'Strict Venue-Only Policy: only commercial salon premises can list Empty Chairs.'
          : '';
      case 'ownerName':
        return payload.ownerName.length >= 2
          ? ''
          : 'Please enter the owner or manager name.';
      case 'email':
        return isValidEmail(payload.email)
          ? ''
          : 'Please enter a valid work email address.';
      case 'phone':
        return isValidSaPhone(payload.phone)
          ? ''
          : 'Please enter a valid South African contact number (e.g. 021 000 0000).';
      case 'city':
        return LAUNCH_CITIES.has(payload.city)
          ? ''
          : 'Please select Cape Town (CPT) or Johannesburg (JHB).';
      case 'suburb':
        return payload.suburb.length >= 2
          ? ''
          : 'Please enter your salon suburb.';
      case 'streetAddress':
        if (payload.streetAddress.length < 5) {
          return 'Please enter your commercial street address.';
        }
        return hasResidentialTerm(payload.streetAddress)
          ? 'Strict Venue-Only Policy: only commercial salon premises can list Empty Chairs.'
          : '';
      case 'availableChairs':
        return Number.isInteger(payload.availableChairs) &&
          payload.availableChairs >= 1 &&
          payload.availableChairs <= 50
          ? ''
          : 'Please enter between 1 and 50 spare nail stations.';
      case 'suggestedChairFeeZar':
        return Number.isFinite(payload.suggestedChairFeeZar) &&
          payload.suggestedChairFeeZar >= 0 &&
          payload.suggestedChairFeeZar <= 500
          ? ''
          : 'Please enter a chair-use rate between R0 and R500 per 30 min (recommended R30-R48/30 min).';
      case 'quietDaysWindow':
        return payload.quietDaysWindow.length >= 2
          ? ''
          : 'Please enter your quiet mid-week hours (e.g. Tue - Thu, 09:30 - 14:30).';
      case 'popiaConsent':
        return payload.popiaConsent === true
          ? ''
          : 'Please accept the POPIA commercial salon verification terms.';
      default:
        return '';
    }
  }

  function validateWaitlistField(fieldName, payload) {
    switch (fieldName) {
      case 'firstName':
        return payload.firstName.length >= 2
          ? ''
          : 'Please enter your first name (at least 2 characters).';
      case 'city':
        return LAUNCH_CITIES.has(payload.city)
          ? ''
          : 'Please select Cape Town (CPT) or Johannesburg (JHB).';
      case 'email':
        return isValidEmail(payload.email)
          ? ''
          : 'Please enter a valid email address.';
      case 'popiaConsent':
        return payload.popiaConsent === true
          ? ''
          : 'Please agree to receive launch updates in line with POPIA.';
      default:
        return '';
    }
  }

  function createRateLimiter(maxSubmissions, windowMs) {
    const history = new Map();
    return function canSubmit(bucket) {
      const now = Date.now();
      const recent = (history.get(bucket) || []).filter((t) => now - t < windowMs);
      if (recent.length >= maxSubmissions) {
        return false;
      }
      recent.push(now);
      history.set(bucket, recent);
      return true;
    };
  }

  const canSubmitForm = createRateLimiter(3, 60000);

  function showStatus(elementId, message, isSuccess) {
    const el = document.getElementById(elementId);
    if (!el) return;
    el.textContent = sanitiseText(message, 280);
    el.className = 'status-banner ' + (isSuccess ? 'success' : 'error');
  }

  function clearStatus(elementId) {
    const el = document.getElementById(elementId);
    if (!el) return;
    el.textContent = '';
    el.className = 'status-banner';
  }

  function setFieldError(field, message) {
    if (!field) return;
    const errorId = field.getAttribute('data-error');
    const hasError = Boolean(message);
    field.setAttribute('aria-invalid', hasError ? 'true' : 'false');

    if (errorId) {
      const ids = (field.getAttribute('aria-describedby') || '')
        .split(/\s+/)
        .filter((id) => id && id !== errorId);
      if (hasError) {
        ids.push(errorId);
      }
      if (ids.length > 0) {
        field.setAttribute('aria-describedby', ids.join(' '));
      } else {
        field.removeAttribute('aria-describedby');
      }

      const errorEl = document.getElementById(errorId);
      if (errorEl) {
        errorEl.textContent = hasError ? sanitiseText(message, 200) : '';
        errorEl.hidden = !hasError;
      }
    }
  }

  function clearAllFieldErrors(form) {
    const fields = form.querySelectorAll('input, select, textarea');
    fields.forEach((field) => setFieldError(field, ''));
  }

  function renderShowcase(cityFilter) {
    const grid = document.getElementById('showcase-grid');
    if (!grid) return;

    while (grid.firstChild) {
      grid.removeChild(grid.firstChild);
    }

    const items = SEED_SHOWCASE.filter(
      (item) => cityFilter === 'ALL' || item.city === cityFilter
    );

    items.forEach((item) => {
      const card = document.createElement('article');
      card.className = 'contract-card';

      const media = document.createElement('div');
      media.className = 'contract-media';

      if (item.image) {
        const img = document.createElement('img');
        img.className = 'contract-photo';
        img.setAttribute('src', item.image);
        img.setAttribute('alt', item.alt || item.title);
        img.setAttribute('loading', 'lazy');
        img.setAttribute('decoding', 'async');
        media.appendChild(img);
      }

      const badge = document.createElement('span');
      badge.className = 'tier-badge';
      badge.textContent = item.city + ' · ' + item.tierLabel;
      media.appendChild(badge);

      const body = document.createElement('div');
      body.className = 'contract-body';

      const title = document.createElement('h3');
      title.className = 'contract-title';
      title.textContent = item.title;

      const meta = document.createElement('p');
      meta.className = 'contract-meta';
      meta.textContent = item.techName + ' · ' + item.venueName;

      const footer = document.createElement('div');
      footer.className = 'contract-footer';

      const priceGroup = document.createElement('div');
      const price = document.createElement('span');
      price.className = 'price-stamp tabular';
      price.textContent = 'R' + String(item.priceZar);

      const duration = document.createElement('span');
      duration.className = 'duration-stamp tabular';
      duration.textContent = String(item.durationMins) + ' mins';

      priceGroup.appendChild(price);
      priceGroup.appendChild(duration);

      const cta = document.createElement('a');
      cta.className = 'contract-cta';
      cta.setAttribute('href', WEB_APP_URL + '/?mode=login');
      cta.textContent = 'Book look →';

      footer.appendChild(priceGroup);
      footer.appendChild(cta);

      body.appendChild(title);
      body.appendChild(meta);
      body.appendChild(footer);

      card.appendChild(media);
      card.appendChild(body);
      grid.appendChild(card);
    });
  }

  async function postJsonSafe(endpoint, payload) {
    if (window.location.protocol === 'file:') {
      return { ok: true, localPreview: true };
    }
    const response = await fetch(API_BASE + endpoint, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });
    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      throw new Error(data.error || 'Submission rejected by server.');
    }
    return data;
  }

  function initShowcaseFilters() {
    const buttons = document.querySelectorAll('[data-city-filter]');
    if (!buttons.length) return;
    renderShowcase('ALL');
    buttons.forEach((btn) => {
      btn.addEventListener('click', () => {
        buttons.forEach((b) => {
          b.classList.remove('active');
          b.setAttribute('aria-pressed', 'false');
        });
        btn.classList.add('active');
        btn.setAttribute('aria-pressed', 'true');
        renderShowcase(btn.getAttribute('data-city-filter') || 'ALL');
      });
    });
  }

  function wireFormSubmission(config) {
    const form = document.getElementById(config.formId);
    if (!form) return;
    const submitBtn = form.querySelector('button[type="submit"]');
    const defaultBtnText = submitBtn ? submitBtn.textContent : 'Submit';
    const fields = Array.from(form.querySelectorAll('input, select, textarea'));

    fields.forEach((field) => {
      field.addEventListener('blur', () => {
        const hasValue = field.type === 'checkbox' ? field.checked : String(field.value || '').trim().length > 0;
        if (!hasValue && field.getAttribute('aria-invalid') !== 'true') {
          return;
        }
        const payload = config.readPayload(form);
        const error = config.validateField(field.name, payload);
        setFieldError(field, error);
      });

      field.addEventListener('input', () => {
        if (field.getAttribute('aria-invalid') === 'true') {
          const payload = config.readPayload(form);
          const error = config.validateField(field.name, payload);
          setFieldError(field, error);
        }
      });

      field.addEventListener('change', () => {
        if (field.getAttribute('aria-invalid') === 'true' || field.type === 'checkbox' || field.tagName === 'SELECT') {
          const payload = config.readPayload(form);
          const error = config.validateField(field.name, payload);
          setFieldError(field, error);
        }
      });
    });

    form.addEventListener('submit', async (event) => {
      event.preventDefault();
      if (submitBtn && submitBtn.disabled) {
        return;
      }

      clearStatus(config.statusId);
      const payload = config.readPayload(form);
      let firstInvalidField = null;
      let firstErrorMessage = '';

      fields.forEach((field) => {
        const error = config.validateField(field.name, payload);
        setFieldError(field, error);
        if (error && !firstInvalidField) {
          firstInvalidField = field;
          firstErrorMessage = error;
        }
      });

      if (firstInvalidField) {
        showStatus(config.statusId, firstErrorMessage, false);
        if (typeof firstInvalidField.focus === 'function') {
          firstInvalidField.focus();
        }
        return;
      }

      if (!canSubmitForm(config.rateLimitKey)) {
        showStatus(
          config.statusId,
          'Rate limit reached. Please wait a minute before submitting again.',
          false
        );
        return;
      }

      if (submitBtn) {
        submitBtn.disabled = true;
        submitBtn.setAttribute('aria-busy', 'true');
        submitBtn.textContent = 'Submitting...';
      }

      try {
        await postJsonSafe(config.endpoint, payload);
        form.reset();
        clearAllFieldErrors(form);
        showStatus(config.statusId, config.onSuccessMessage(payload), true);
      } catch (err) {
        showStatus(
          config.statusId,
          err && err.message
            ? err.message
            : 'Could not reach the server. Please check your connection and try again.',
          false
        );
      } finally {
        if (submitBtn) {
          submitBtn.disabled = false;
          submitBtn.removeAttribute('aria-busy');
          submitBtn.textContent = defaultBtnText;
        }
      }
    });
  }

  function readTechPayload(form) {
    const data = new FormData(form);
    return {
      fullName: sanitiseText(data.get('fullName'), 120),
      instagramHandle: sanitiseText(data.get('instagramHandle'), 80),
      email: sanitiseText(data.get('email'), 160),
      phone: sanitiseText(data.get('phone'), 32),
      city: sanitiseText(data.get('city'), 10),
      venueType: sanitiseText(data.get('venueType'), 64),
      venueName: sanitiseText(data.get('venueName'), 140),
      venueAddress: sanitiseText(data.get('venueAddress'), 240),
      specialty: sanitiseText(data.get('specialty'), 140),
      basePriceRangeZar: sanitiseText(data.get('basePriceRangeZar'), 40),
      popiaConsent: Boolean(data.get('popiaConsent')),
    };
  }

  function readSalonPayload(form) {
    const data = new FormData(form);
    const rawChairs = sanitiseText(String(data.get('availableChairs') ?? ''), 16);
    const rawFee = sanitiseText(String(data.get('suggestedChairFeeZar') ?? ''), 16);
    return {
      salonName: sanitiseText(data.get('salonName'), 140),
      ownerName: sanitiseText(data.get('ownerName'), 120),
      email: sanitiseText(data.get('email'), 160),
      phone: sanitiseText(data.get('phone'), 32),
      city: sanitiseText(data.get('city'), 10),
      suburb: sanitiseText(data.get('suburb'), 100),
      streetAddress: sanitiseText(data.get('streetAddress'), 240),
      availableChairs: rawChairs === '' ? NaN : Number(rawChairs),
      suggestedChairFeeZar: rawFee === '' ? NaN : Number(rawFee),
      quietDaysWindow: sanitiseText(data.get('quietDaysWindow'), 120),
      popiaConsent: Boolean(data.get('popiaConsent')),
    };
  }

  function readWaitlistPayload(form) {
    const data = new FormData(form);
    return {
      firstName: sanitiseText(data.get('firstName'), 80),
      city: sanitiseText(data.get('city'), 10),
      email: sanitiseText(data.get('email'), 160),
      preferredLook: sanitiseText(data.get('preferredLook') || 'BIAB & Micro French', 120),
      popiaConsent: Boolean(data.get('popiaConsent')),
    };
  }

  function initTechForm() {
    wireFormSubmission({
      formId: 'tech-application-form',
      statusId: 'tech-form-status',
      endpoint: '/submitTechApplication',
      rateLimitKey: 'tech',
      readPayload: readTechPayload,
      validateField: validateTechField,
      onSuccessMessage: (payload) =>
        'Application received for ' +
        payload.city +
        '. Aqeelah or Rio will review your commercial venue details shortly.',
    });
  }

  function initSalonForm() {
    wireFormSubmission({
      formId: 'salon-application-form',
      statusId: 'salon-form-status',
      endpoint: '/submitSalonApplication',
      rateLimitKey: 'salon',
      readPayload: readSalonPayload,
      validateField: validateSalonField,
      onSuccessMessage: (payload) =>
        'Empty Chair listing submitted for ' +
        payload.city +
        '. Our team will verify your salon stations.',
    });
  }

  function initWaitlistForm() {
    wireFormSubmission({
      formId: 'waitlist-form',
      statusId: 'waitlist-form-status',
      endpoint: '/submitWaitlistClaim',
      rateLimitKey: 'waitlist',
      readPayload: readWaitlistPayload,
      validateField: validateWaitlistField,
      onSuccessMessage: (payload) =>
        'You are on the ' +
        payload.city +
        ' launch waitlist! We will notify you as soon as bookings open.',
    });
  }

  function initMobileNav() {
    const header = document.querySelector('.site-header');
    const toggleBtn = document.getElementById('nav-toggle');
    const navList = document.getElementById('primary-nav-list');
    if (!header || !toggleBtn || !navList) return;

    header.classList.add('nav-ready');

    function setNavOpen(open, options) {
      const opts = options || {};
      header.classList.toggle('nav-open', open);
      toggleBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
      toggleBtn.setAttribute(
        'aria-label',
        open ? 'Close navigation menu' : 'Open navigation menu'
      );
      if (open) {
        const firstLink = navList.querySelector('a');
        if (firstLink && typeof firstLink.focus === 'function') {
          firstLink.focus();
        }
      } else if (opts.restoreFocus && typeof toggleBtn.focus === 'function') {
        toggleBtn.focus();
      }
    }

    toggleBtn.addEventListener('click', () => {
      const isOpen = header.classList.contains('nav-open');
      setNavOpen(!isOpen);
    });

    navList.addEventListener('click', (event) => {
      if (event.target && event.target.closest('a')) {
        setNavOpen(false);
      }
    });

    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape' && header.classList.contains('nav-open')) {
        setNavOpen(false, { restoreFocus: true });
      }
    });

    document.addEventListener('click', (event) => {
      if (
        header.classList.contains('nav-open') &&
        event.target &&
        !header.contains(event.target)
      ) {
        setNavOpen(false);
      }
    });

    if (typeof window.matchMedia === 'function') {
      const desktopQuery = window.matchMedia('(min-width: 881px)');
      const handleViewportChange = (mqEvent) => {
        if (mqEvent.matches && header.classList.contains('nav-open')) {
          setNavOpen(false);
        }
      };
      if (typeof desktopQuery.addEventListener === 'function') {
        desktopQuery.addEventListener('change', handleViewportChange);
      } else if (typeof desktopQuery.addListener === 'function') {
        desktopQuery.addListener(handleViewportChange);
      }
    }
  }

  function calculateSalonChairEstimate(input) {
    const chairs = Math.min(50, Math.max(1, Math.round(Number(input.chairs) || 1)));
    const bookingsPerChairPerWeek = Math.min(
      40,
      Math.max(1, Math.round(Number(input.bookingsPerChairPerWeek) || 1))
    );
    const durationMins = Math.min(
      240,
      Math.max(30, Math.round(Number(input.durationMins) || 90))
    );
    const ratePer30MinZar = Math.min(
      500,
      Math.max(0, Math.round(Number(input.ratePer30MinZar) || 0))
    );
    const sampleLookPriceZar = Math.max(
      MIN_BASE_PRICE_ZAR,
      Math.round(Number(input.sampleLookPriceZar) || 450)
    );

    const blocks = Math.max(1, Math.ceil(durationMins / 30));
    const rawChairFeeZar = blocks * ratePer30MinZar;
    const maxAllowedChairFeeZar = Math.floor(
      sampleLookPriceZar * MAX_CHAIR_FEE_RATIO
    );
    const isCapCompliant = rawChairFeeZar <= maxAllowedChairFeeZar;
    const effectiveChairFeeZar = Math.min(rawChairFeeZar, maxAllowedChairFeeZar);
    const weeklyBookings = chairs * bookingsPerChairPerWeek;
    const weeklyRevenueZar = weeklyBookings * effectiveChairFeeZar;
    const monthlyRevenueZar = Math.round(weeklyRevenueZar * 4.33);

    return {
      chairs,
      bookingsPerChairPerWeek,
      durationMins,
      blocks,
      ratePer30MinZar,
      sampleLookPriceZar,
      rawChairFeeZar,
      maxAllowedChairFeeZar,
      effectiveChairFeeZar,
      isCapCompliant,
      weeklyBookings,
      weeklyRevenueZar,
      monthlyRevenueZar,
    };
  }

  function initSalonCalculator() {
    const chairsInput = document.getElementById('calc-chairs');
    const bookingsInput = document.getElementById('calc-bookings');
    const durationInput = document.getElementById('calc-duration');
    const rateInput = document.getElementById('calc-rate');
    const lookPriceInput = document.getElementById('calc-look-price');
    const perBookingEl = document.getElementById('calc-per-booking');
    const weeklyEl = document.getElementById('calc-weekly');
    const monthlyEl = document.getElementById('calc-monthly');
    const capStatusEl = document.getElementById('calc-cap-status');

    if (
      !chairsInput ||
      !bookingsInput ||
      !durationInput ||
      !rateInput ||
      !lookPriceInput ||
      !perBookingEl ||
      !weeklyEl ||
      !monthlyEl ||
      !capStatusEl
    ) {
      return;
    }

    function updateCalculator() {
      const estimate = calculateSalonChairEstimate({
        chairs: chairsInput.value,
        bookingsPerChairPerWeek: bookingsInput.value,
        durationMins: durationInput.value,
        ratePer30MinZar: rateInput.value,
        sampleLookPriceZar: lookPriceInput.value,
      });

      perBookingEl.textContent =
        'R' + String(estimate.effectiveChairFeeZar) + ' (' + String(estimate.blocks) + ' x 30-min blocks)';
      weeklyEl.textContent = 'R' + estimate.weeklyRevenueZar.toLocaleString('en-ZA');
      monthlyEl.textContent = 'R' + estimate.monthlyRevenueZar.toLocaleString('en-ZA');

      if (estimate.isCapCompliant) {
        capStatusEl.className = 'calc-cap-badge';
        capStatusEl.textContent =
          '35% cap compliant: R' +
          String(estimate.rawChairFeeZar) +
          ' is within the R' +
          String(estimate.maxAllowedChairFeeZar) +
          ' cap on a R' +
          String(estimate.sampleLookPriceZar) +
          ' look.';
      } else {
        capStatusEl.className = 'calc-cap-badge warn';
        capStatusEl.textContent =
          'Capped at 35% of look price: R' +
          String(estimate.rawChairFeeZar) +
          ' exceeds R' +
          String(estimate.maxAllowedChairFeeZar) +
          ' on a R' +
          String(estimate.sampleLookPriceZar) +
          ' look. Estimates use the R' +
          String(estimate.effectiveChairFeeZar) +
          ' cap.';
      }
    }

    [chairsInput, bookingsInput, durationInput, rateInput, lookPriceInput].forEach(
      (field) => {
        field.addEventListener('input', updateCalculator);
        field.addEventListener('change', updateCalculator);
      }
    );

    updateCalculator();
  }

  document.addEventListener('DOMContentLoaded', () => {
    initMobileNav();
    initShowcaseFilters();
    initSalonCalculator();
    initTechForm();
    initSalonForm();
    initWaitlistForm();
  });

  const api = {
    WEB_APP_URL,
    MIN_BASE_PRICE_ZAR,
    MAX_CHAIR_FEE_RATIO,
    sanitiseText,
    hasResidentialTerm,
    isValidEmail,
    normaliseSaPhone,
    isValidSaPhone,
    validateBasePriceRange,
    validateTechField,
    validateSalonField,
    validateWaitlistField,
    calculateSalonChairEstimate,
    initMobileNav,
    initShowcaseFilters,
    initSalonCalculator,
    initTechForm,
    initSalonForm,
    initWaitlistForm,
  };

  if (typeof globalThis !== 'undefined') {
    globalThis.__GLOSSIT_PUBLIC__ = api;
  }
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  }
})();
