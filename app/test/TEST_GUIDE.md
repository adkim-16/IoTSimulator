# Test Guide

## Overview
This document describes all tests available in the application and how to run them.

## Test Files

### Backend Tests

#### 1. **accounts_test.exs** (Existing)
Tests user authentication and account management:
- User authentication (valid/invalid credentials)
- User retrieval functions
- Username lookups
- User changeset validation

#### 2. **simulations_test.exs** (Existing)
Tests simulation CRUD operations:
- List user simulations
- Get simulation by ID
- Create/update/delete simulations
- Ownership validation
- Device count calculations

#### 3. **running_simulations_test.exs** (Existing)
Tests the ETS-based running simulations tracker:
- Setting/getting running simulations
- Stopping simulations
- Multi-user independence

#### 4. **device_models_test.exs** (NEW)
Tests device model schema and database operations:
- Device model changeset validation
- Required field validation
- Unique constraint enforcement
- Database CRUD operations

#### 5. **mqtt_topic_manager_test.exs** (NEW)
Tests MQTT topic generation:
- Config topic generation
- Status topic generation
- Devices topic generation
- Edge cases (zero, negative, empty IDs)

#### 6. **mqtt_subscriber_handler_test.exs** (NEW)
Tests MQTT message handling:
- Status message parsing
- Device telemetry handling
- PubSub broadcast verification
- Invalid JSON handling
- Connection/subscription callbacks

#### 7. **simulation_device_count_test.exs** (NEW)
Tests device count calculation logic:
- Multiple model quantities
- Empty and nil cases
- Database storage and retrieval
- Edge cases (large numbers, zeros)

## Running Tests

### Run All Tests
```bash
docker-compose exec phoenix-app mix test
```

### Run Specific Test File
```bash
# Run device models tests
docker-compose exec phoenix-app mix test test/app_backend/device_models_test.exs

# Run MQTT tests
docker-compose exec phoenix-app mix test test/app_backend/mqtt_topic_manager_test.exs
docker-compose exec phoenix-app mix test test/app_backend/mqtt_subscriber_handler_test.exs

# Run simulation device count tests
docker-compose exec phoenix-app mix test test/app_backend/simulation_device_count_test.exs
```

### Run Tests with Details
```bash
# Verbose output
docker-compose exec phoenix-app mix test --trace

# Show test timings
docker-compose exec phoenix-app mix test --slowest 10
```

### Run Failed Tests Only
```bash
docker-compose exec phoenix-app mix test --failed
```

### Run Tests with Coverage
```bash
docker-compose exec phoenix-app mix coveralls
docker-compose exec phoenix-app mix coveralls.html
```

## Test Coverage Summary

### ✅ Well Tested
- User authentication
- Simulation CRUD operations
- Running simulations tracker
- Device model validation
- MQTT topic generation
- Device count calculations

### 🚧 Needs More Tests
- Controller/LiveView integration tests
- MQTT Publisher functions
- Docker Manager functions
- Error handling edge cases
- Authentication controllers
- Session management

## Adding New Tests

### For Context Modules (Business Logic)
```elixir
defmodule AppBackend.MyContextTest do
  use AppBackend.DataCase, async: true
  
  describe "function_name/1" do
    test "does something" do
      # Test logic
    end
  end
end
```

### For Controllers/LiveViews
```elixir
defmodule AppWeb.MyControllerTest do
  use AppWeb.ConnCase, async: true
  
  test "GET /path", %{conn: conn} do
    conn = get(conn, ~p"/path")
    assert html_response(conn, 200)
  end
end
```

### For GenServers/Processes
```elixir
defmodule AppBackend.MyGenServerTest do
  use ExUnit.Case, async: true
  
  setup do
    {:ok, pid} = start_supervised(MyGenServer)
    {:ok, pid: pid}
  end
  
  test "handles call", %{pid: pid} do
    assert :ok = GenServer.call(pid, :message)
  end
end
```

## Test Patterns

### AAA Pattern (Arrange-Act-Assert)
```elixir
test "user can update their profile" do
  # Arrange
  user = insert_user(%{name: "Original"})
  
  # Act
  {:ok, updated} = Accounts.update_user(user.id, %{name: "Updated"})
  
  # Assert
  assert updated.name == "Updated"
end
```

### Testing PubSub
```elixir
test "broadcasts device update" do
  Phoenix.PubSub.subscribe(AppBackend.PubSub, "topic")
  
  MyModule.trigger_broadcast()
  
  assert_receive {:message, data}, 1000
end
```

### Testing Database
```elixir
test "creates record in database" do
  attrs = %{field: "value"}
  assert {:ok, record} = MyContext.create(attrs)
  assert record.field == "value"
  
  # Verify in database
  from_db = Repo.get(MySchema, record.id)
  assert from_db.field == "value"
end
```

## Tips

1. **Use `async: true`** when tests don't share state
2. **Name tests descriptively** - "creates user with valid email" not "test 1"
3. **Test edge cases** - nil, empty, invalid inputs
4. **Use setup blocks** for common test data
5. **Keep tests focused** - one concept per test
6. **Test behavior, not implementation**

## Current Test Statistics

Run this to see coverage:
```bash
docker-compose exec phoenix-app mix test --cover
```

## Next Steps

Consider adding tests for:
1. Auth controller (login/logout flow)
2. LiveView interactions (device control, simulation management)
3. MQTT Publisher functions (set_device_count, get_device_count)
4. Docker Manager (container lifecycle)
5. Error handling scenarios
6. Integration tests (full user flows)

