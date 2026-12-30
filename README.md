# Automatio for IRC clients

Ask the [Automatio](https://automatio.ai) AI agent from WeeChat or irssi. Answers are shown only to you, never sent to a channel.

```
/automatio <task>
/automatio search <words>
/automatio read <address>
```

Make an API key at https://automatio.ai/integrations?tab=api-keys. Calls use the credits of your account. Free to start: 1,000 credits, no card.

## WeeChat (4.1.0 or newer)

```
/python load automatio.py
/secure set automatio_key <key>
```

## irssi

Needs IO::Socket::SSL.

```
/script load automatio.pl
/set automatio_key <key>
```

`/set` saves the key in the irssi config file. To avoid that, leave the setting empty and start irssi with `AUTOMATIO_API_KEY` set.

## Test

`test/run.sh` loads both scripts in the real clients against a fake API (needs weechat, irssi and tmux).
