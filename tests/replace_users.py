import re

path = r"tests\SurplusPlatformApi.FunctionalTests\FunctionalTests.cs"
with open(path, "r", encoding="utf-8") as f:
    content = f.read()

pattern = re.compile(
    r'var\s+(\w+)\s*=\s*new User\s*\{\s*Id\s*=\s*Guid\.NewGuid\(\),\s*FirebaseUid\s*=\s*([^,\n]+),\s*Name\s*=\s*([^,\n]+),\s*Email\s*=\s*([^,\n]+),\s*Phone\s*=\s*([^,\n]+),\s*CreatedAt\s*=\s*DateTime\.UtcNow\s*\};',
    re.MULTILINE
)

def replace_fn(match):
    var_name = match.group(1)
    uid = match.group(2).strip()
    name = match.group(3).strip()
    email = match.group(4).strip()
    phone = match.group(5).strip()
    return f"var {var_name} = CreateTestUser({uid}, {name}, {email}, {phone});"

new_content = pattern.sub(replace_fn, content)

with open(path, "w", encoding="utf-8") as f:
    f.write(new_content)

print("Replacement complete.")
