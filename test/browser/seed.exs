# The one who signs in at /dev/login, in a household that has picked its language.
{:ok, user} =
  Tore.Accounts.sign_in(%{"sub" => "dev", "preferred_username" => "dev", "name" => "Dev"})

{_user, scope} = Tore.Accounts.get_session(user.id)
{:ok, _household} = Tore.Household.set_locale(scope, "sv")
