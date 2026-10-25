-- Hesap silme artık yalnızca `delete-account` Edge Function'ı üzerinden yapılır: fonksiyon önce
-- Apple bağlantısını iptal eder (App Store kuralı 5.1.1(v)), sonra kullanıcıyı siler. İptali
-- atlayarak hesap silmeye izin veren SQL yolu kaldırılır. reader_state ve events, auth.users'a
-- `on delete cascade` ile bağlı olduğu için kullanıcıyla birlikte silinmeye devam eder.

drop function public.delete_account();
drop function private.delete_account();
