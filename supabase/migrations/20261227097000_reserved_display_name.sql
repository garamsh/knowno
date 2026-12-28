-- The service's own name, alone or with a word that claims to speak for it, is not a user's to take
-- as the display name shown with public decks. No existing row is read or changed.

-- Whether [name] is the service's name, a role before or after it or none, and numbers after it. It is
-- compared taken apart by NFKD, so that accents and dots come off, in lower case, with the letters
-- drawn like Latin ones read as those, without anything that is no letter or digit, and put together
-- again, so that Hangul is whole. The letters are Cyrillic, Greek, small capitals, others, Lisu, and
-- the black squares, black circles and flags, in the order of the lines they are read as.
-- The Hangul fillers, two once taken apart, are letters that draw nothing, some combining marks are
-- letters too, and the collation is named so that the answer does not follow the database's.
create function private.reserved_display_name(name text) returns boolean
language sql
immutable
set search_path = ''
as $$
  select normalize(
    regexp_replace(
      translate(
        lower(normalize(name, nfkd) collate pg_catalog.pg_c_utf8),
        'асԁеһікҡӄӏмнипоөрѕтшѡԝ'
        || 'αςεηικμνοσρτυω'
        || 'ᴀᴄᴅᴇꜰʜɪᴋʟᴍɴᴏᴘʀꜱᴛᴜᴠᴡ'
        || 'đƒħıƙĸłŋɲøɵօŧ〇⓿'
        || 'ꓗꓠꓳꓪ'
        || '🅰🅱🅲🅳🅴🅵🅶🅷🅸🅹🅺🅻🅼🅽🅾🅿🆀🆁🆂🆃🆄🆅🆆🆇🆈🆉'
        || '🅐🅑🅒🅓🅔🅕🅖🅗🅘🅙🅚🅛🅜🅝🅞🅟🅠🅡🅢🅣🅤🅥🅦🅧🅨🅩'
        || '🇦🇧🇨🇩🇪🇫🇬🇭🇮🇯🇰🇱🇲🇳🇴🇵🇶🇷🇸🇹🇺🇻🇼🇽🇾🇿',
        'acdehikkklmnnnoopstwww'
        || 'acenikmnooptuw'
        || 'acdefhiklmnoprstuvw'
        || 'dfhikklnnoootoo'
        || 'know'
        || 'abcdefghijklmnopqrstuvwxyz'
        || 'abcdefghijklmnopqrstuvwxyz'
        || 'abcdefghijklmnopqrstuvwxyz'),
      '[^[:alnum:]]|[\u0300-\u036F\u115F\u1160]', '', 'g'),
    nfc)
    ~ ('^(the|' || roles || ')*(알아몰라|kn[o0](w|vv)n[o0])(' || roles || '|[[:digit:]])*$')
  from (values ('공식|운영자|운영진|운영|관리자|관리|고객센터|고객지원|지원|직원|계정|팀|대표|본사|개발자|서비스|앱'
    || '|[o0]fficial|admin|team|supp[o0]rt|staff|help|ce[o0]|app|service|k[o0]rea')) as words (roles)
$$;

-- Refuses the name to a signed-in user, whichever way the write came. A write with no user behind
-- it, the service role's or an operator's, may give it to the service's own account.
create function private.refuse_reserved_display_name() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is not null and private.reserved_display_name(new.display_name) then
    raise exception 'reserved_display_name' using errcode = '23514';
  end if;
  return null;
end;
$$;

revoke all on function private.reserved_display_name(text) from public;
revoke all on function private.refuse_reserved_display_name() from public;

-- After the row, so that the upsert both clients send is judged by what it did: a stored name sent
-- again is no change, and its holder keeps it.
create trigger refuse_reserved_display_name_insert
  after insert on public.profiles
  for each row execute function private.refuse_reserved_display_name();
create trigger refuse_reserved_display_name_update
  after update on public.profiles
  for each row when (old.display_name is distinct from new.display_name)
  execute function private.refuse_reserved_display_name();
