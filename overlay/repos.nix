let
  yhwhPins = import ./yhwh-sources.nix;
  # Keep the package and installed directory names used by older Wnix setups.
  archive = repo: rev: { owner = "yhwhs-sacred-landfill"; inherit repo rev; };
in
{
  logos-demos = {
    ".github" = "5206501a5cdb03525ad51c18a4159846bd7bb31e";
    "logos-demos.github.io" = archive "the-book-of-we.github.io" "c34e3070847d9b8d8c346b0abc63653d11d33d5e";
    sudocode = "912efeaaeee254e1f263d304858d6d7b8b07c33c";
    we-the-nameless = "5c84819639285b7a25ea327f040277c4f635f3df";
  };
  shower-shoes = {
    ".github" = "1c0c2953eafafbbffc2ef905f8ea9a8ae3b2c792";
    a-taste-of-cun = "187eb856ecbe778350d745d6bf799b243809efac";
    heisig = "d56272869d2ce4d6ba8e1faf2784862d0c9bc6be";
    "shower-shoes.github.io" = archive "new-human-school.github.io" "c066b6b17329369cb24777ef73259cc986e308a7";
    the-alphabet = "c63ffed707307a1283f14a5a7931cb1e454f07f0";
    the-big-ld-dict = "f9b249aeb0b45ec226fd3e51ccce3f0826302cb6";
  };
  the-old-books = {
    ".github" = "e5dd65048404eee32c3ba3dcb998d3fa66f43085";
    babylon = "72bba4ba911b88e19c1fb69daf71f5bf70ec0eb5";
    china = "cd9c458e478928695357e6a236f1d35023ef6e4a";
    dream = "293f9c5918c6cb61d2ee7c740297a0995ec43fa7";
    england = "b29183723138622c73c8c0ffe666e3116eceadc2";
    gilgamesh = "85c7776c12c2f6c731117d20c8c374a9008bb770";
    greece = "b08e0c0c0a3090c9135e644bdfe4a686d21f23ae";
    india = "fa00d3210b661f9d54eeabfea92015320c68cdd1";
    rome = "5b4c9e67638e9f939eb138c53d02a03d16355193";
    "the-old-books.github.io" = archive "old-world-books.github.io" "e66c5bc22cb306210515445ae34d3579f7aebe1e";
  };
  the-root-enterprise = {
    ".github" = "43ed781c88ce2ca1e18afbd0b2e5d4b0c7c34a78";
    "the-root-enterprise.github.io" = archive "the-book-of-us.github.io" "942d4438428e3631c37960d9ae7fb9789bc14b96";
  };
  the-third-mountain = {
    ".github" = "1c26b08f5ab13ce6d0a32d6cfbda06447f1ac334";
    ix = archive "ix-2" "4288d07edf5a1b837816974bc63d622301a0dca6";
    lord = { owner = "new-human-shell"; repo = "lord"; rev = "aa8bc8fb6b579b3efe9e72a228055485e685046a"; };
    "the-third-mountain.github.io" = archive "new-human-shell.github.io" "ac275246b8646ac390d0665fcd4858e537099f78";
    the-we-board = "3602c86cc64464562cc3e5dc3ba045477a44f723";
    vision = "46b7f1649544e6bd82a272d6c457286285b05f1f";
  } // builtins.mapAttrs (repo: pin: {
    owner = pin.owner or "the-third-mountain";
    inherit repo;
    inherit (pin) rev;
  }) yhwhPins;
  thedynamiclinker = {
    ".github" = "6cc1ac1bf44e66687006892f47bb00f7b4de794e";
    exec = "14abc4da93620f80c8af5428bd0bc40c3d327611";
    the-root-enterprise = "3c8f8eaeae42ad22ed14af1c99e9eb0c26bf9907";
    "thedynamiclinker.com" = "ea6b0f49097647a061c11e99c65db29255f8283b";
    "thedynamiclinker.github.io" = archive "thedynamiclinker.github.io" "a85ac098c8495dd6707d3c9d1ea234763fa3e133";
    "wethenameless.com" = {
      owner = "thedynamiclinker";
      repo = "the-book-of-we.org";
      rev = "667ecf290a7480a8802f05b4e2bfb981fce61daf";
    };
  };
  worse-is-better = {
    ".github" = "e8180367d6523872b37665684cbadb36bd3c7ab2";
    babel = { owner = "old-world-code"; repo = "babel"; rev = "d56b180d8b1499160275fe188ac521b3b9cf80b0"; };
    godel = "757849558227a96178f0598965fd781abe2e05be";
    grug = "5036eb04ec5750d92e4170cdde6ec33e4609ffe9";
    jwnix = { owner = "old-world-code"; repo = "jwnix"; rev = "bf52e98412ca2d9c333563dc2d4c3e4864dda8ab"; };
    noelf = { owner = "old-world-code"; repo = "noelf"; rev = "42d3b79ca9d97904410226eae31ca511178b337b"; };
    rubberhose = "40fe2fd78b57633fd2ae0e673cb43714a31328a2";
    "worse-is-better.github.io" = archive "old-world-code.github.io" "38f0b87321f89d1e35c42587aa1adf3c576a41d7";
  };
  yhwhs-sacred-landfill = {
    ".github" = "db0bc72fa9f341c2b0974d648f49a68bec9e6fcc";
    alpha-omega = "030afd23eb9e629811c46bd43e833aa69931d8da";
    assure = "06f06ba86493307f5bf88ee87a59f2ac523d03d1";
    bash = "637f5c8696a6adc9b4519f1cd74aa78492266b7f";
    bash-bug = "89dd2dd972fd0873aef446c05e465e063460f1dc";
    busy = "7d7ceabb47ea67bd81b0e749cc3f7f6d121951e4";
    cobol = "0d6b7e7c8daccded0c9352aa7b0d384296cad8fa";
    data = "85a0c1363d85c38692e6367912789783c2050cba";
    dream = "0bd951df9fa2d0f322c5c3665e20dec72e38dcc7";
    fortran = "c3db13ae46541282dbe70823e3615447cf468813";
    gen = "bd0f2c21e6017e3cb27ccdaa5af8aae72470695d";
    gen2 = "79f4c079f2e4c60f1db7bc1e3142a22f70e450ed";
    grep2 = "ed8dc6d838678a97c73d7cd8b3d277c80cec2be8";
    hello-corporation = "24a174ba0731bdb5f3e6f52e3c6fc1af33fb5ef1";
    hellos = "522296d94e4f26f710cb79ff3a85539afaec0444";
    human-nature-slang = "f8073d42b65b383eb2a0c4bfd959b9a20efef1d0";
    human-says-nonsense = "20ad35b86053c52c07cd56a4e3fefb7d54a0daa3";
    ix = archive "ix-1" "0b2c40436ecdd9ae0d89a2d54be8eeecaeab29d0";
    kernel-and-init = "7235ba764f5837b6bc2d5900472715d1037dde7d";
    LD = "e1ec0964e31bd3a5be029958f202302c326c3636";
    lisp = "7afa33ac4438d1cc057c0b3eb1f7115abb6a49db";
    lord = "11597d28a04bbff3ecc5548c81713d9f9ac20e68";
    man = "08d047422a0ea6c859a949a3e4914ec8bf6aeb2d";
    new-human-school = "6df4765baa7f676a8b5bd25684c66dbaa71f9471";
    nix-on-droid = "f421be8f6962eb5a0bb3131c13a73dc059386d15";
    noelf = "5ac3d08ad3893304dc18f14baaca9cce4e3a61f5";
    noelf-2 = "55c0e4db32c4a03301697c1d3aac49f0905cab64";
    nsh = "9a215ba3bbf3ff261aad1d10997b8e0115c20ea3";
    nsh-book = "089169f459bec135b859fe2b3965c4153bff15d3";
    o = "106f24075b0e44ae407833a8e26efc057b0081c8";
    obsidian-to-book = "175c52cc82559a0c6f85a705f2881b2da63c8f21";
    ordinal = "ffaf80de37db621db069367023f488ba890aeaab";
    overlay = "ef5a0d3baa53ff4f5bcc928c44c1e022f7fdfbd8";
    parso = "0b15dcb818fc7ed43830f9517771017db8cdd99b";
    python = "bb15fab5c1934664afc1340f4a7e20f444aeee77";
    python-head = "35b0294d71a299de9eb3d73ee9c65dfc34c052bf";
    python-lz4 = "36916d76d624c47682d826eec0ebe8b9b8605d1f";
    python-packages = "0b24f93c111ec980284494baa58e98a0c4b285c4";
    radicalize = "6100e4bd2049fb1c6fc84d592f520c21e7125571";
    root = "2edde2c3f6ee2c1aa1c7b15269306796d3ba1634";
    scheme = "b42ba9d76bfba3e67db5d5be6fe8b44235dcd886";
    seneh-nahas-hasen = "708f84e9dce7d38ef8aa130d12366e6da30fa45d";
    shower-shoes = "f7d610fc1d242aecaf8c12f75d88ec082d03134a";
    standard-human-nature = "70f0620afc30c1f9a75eb0e2b1a332f2b981b3da";
    super-human-nonsense = "45ba1ceb6326e59d6617ee9881c06ed07984e493";
    texs = "52a584dcb5ca666c37a568e18a0cc15fe48d8e9a";
    the-radicals = "75b80ccd0b8002ff072d76b5c720770bc040b3e0";
    tmstr = "9a8f97984cbad260374509bf8e40bffb41b20d0d";
    toy = "1b321d8eda2c601fcc2e709c147cd13b294bd6f9";
    vscode = "89e8a90ba97e92089043fc21e4377dc2d24430da";
    we = "db8d86276cf5d7ceda3e9aa6b6eb05d14e2993c2";
    wfs = "879681bb882d39255bdaaf3c520c9c86560058dc";
    white = "380b8b7d70cd52661e16912426bcb05e5a93c4e4";
    wtf-was-this-root = "dbfa1576322eafd3951c6d3427d53bf0aadec84d";
    yhwh-learns-biblical-hebrew = "a939ebcaaf08f9ab153da4a912edec57fe857a65";
    yhwh-shell = "48992814e26b50f1489c2d319892ef027ffbe84c";
  };
}
